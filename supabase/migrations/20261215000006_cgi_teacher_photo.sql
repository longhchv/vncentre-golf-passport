-- Trang giáo viên CGI: ảnh đại diện (thầy cô tự tải, cắt tròn/vuông trên trang, ≤ 50 KB), dùng in lên thẻ học viên.
-- Kho ảnh riêng tư 'cgi-teacher-photos', đường dẫn <user_id>/...; chủ ảnh và quản trị xem bằng link có hạn.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cgi-teacher-photos', 'cgi-teacher-photos', false, 51200, array['image/jpeg', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "cgi teacher photos: chủ ảnh xem" on storage.objects;
create policy "cgi teacher photos: chủ ảnh xem" on storage.objects for select to authenticated
  using (bucket_id = 'cgi-teacher-photos' and public.storage_first_uuid(name) = auth.uid());
drop policy if exists "cgi teacher photos: chủ ảnh tải lên" on storage.objects;
create policy "cgi teacher photos: chủ ảnh tải lên" on storage.objects for insert to authenticated
  with check (bucket_id = 'cgi-teacher-photos' and public.storage_first_uuid(name) = auth.uid());
drop policy if exists "cgi teacher photos: chủ ảnh xoá" on storage.objects;
create policy "cgi teacher photos: chủ ảnh xoá" on storage.objects for delete to authenticated
  using (bucket_id = 'cgi-teacher-photos' and public.storage_first_uuid(name) = auth.uid());
drop policy if exists "cgi teacher photos: admin" on storage.objects;
create policy "cgi teacher photos: admin" on storage.objects for all to authenticated
  using (bucket_id = 'cgi-teacher-photos' and public.is_admin())
  with check (bucket_id = 'cgi-teacher-photos' and public.is_admin());

alter table public.cgi_teacher_regs add column if not exists photo_path text;

create or replace function public.cgi_teacher_set_photo(p_path text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_path is not null and split_part(p_path, '/', 1) <> auth.uid()::text then raise exception 'bad_path' using errcode = '22023'; end if;
  update public.cgi_teacher_regs set photo_path = nullif(p_path, ''), updated_at = now()
   where user_id = auth.uid() and status <> 'cancelled';
  get diagnostics n = row_count;
  if n = 0 then raise exception 'not_registered' using errcode = 'P0002'; end if;
  return jsonb_build_object('photo_path', nullif(p_path, ''));
end $$;

create or replace function public.cgi_teacher_me()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare id jsonb; regs jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  id := public.auth_my_identity();
  select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'course', g.course, 'full_name', g.full_name, 'gender', g.gender,
           'birth_year', g.birth_year, 'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
           'department', g.department, 'homeroom', g.homeroom, 'id_number', g.id_number, 'photo_consent', g.photo_consent,
           'status', g.status, 'cert_url', g.cert_url, 'cert_issued_at', g.cert_issued_at, 'created_at', g.created_at,
           'photo_path', g.photo_path)
           order by g.created_at desc), '[]'::jsonb)
    into regs from public.cgi_teacher_regs g where g.user_id = auth.uid() and g.status <> 'cancelled';
  return jsonb_build_object(
    'full_name', id ->> 'full_name', 'student_code', id ->> 'student_code', 'email', id ->> 'email',
    'is_admin', public.is_admin(), 'regs', regs,
    'files', case when jsonb_array_length(regs) > 0
                  then coalesce((select value from public.app_settings where key = 'cgi_teacher.files'), '[]'::jsonb)
                  else '[]'::jsonb end);
end $$;

revoke execute on function public.cgi_teacher_set_photo(text) from public, anon;
grant execute on function public.cgi_teacher_set_photo(text) to authenticated;
revoke execute on function public.cgi_teacher_me() from public, anon;
grant execute on function public.cgi_teacher_me() to authenticated;
