-- Ảnh thẻ: ban tổ chức tự tải ảnh của mình; ban tổ chức tải ảnh giúp học viên chưa có ảnh.
create table if not exists public.cgi_staff_profile (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  photo_path text check (photo_path is null or char_length(photo_path) <= 300),
  updated_at timestamptz not null default now()
);
alter table public.cgi_staff_profile enable row level security;

-- Ban tổ chức được tải lên / xoá ảnh trong bucket (ảnh học viên).
drop policy if exists "cgi teacher photos: ban tổ chức tải lên" on storage.objects;
create policy "cgi teacher photos: ban tổ chức tải lên" on storage.objects for insert to authenticated
  with check (bucket_id = 'cgi-teacher-photos' and public.cgi_is_staff());
drop policy if exists "cgi teacher photos: ban tổ chức xoá" on storage.objects;
create policy "cgi teacher photos: ban tổ chức xoá" on storage.objects for delete to authenticated
  using (bucket_id = 'cgi-teacher-photos' and public.cgi_is_staff());
-- Học viên xem được ảnh đang gắn với đăng ký của mình (kể cả ảnh do ban tổ chức tải).
drop policy if exists "cgi teacher photos: học viên xem ảnh của mình" on storage.objects;
create policy "cgi teacher photos: học viên xem ảnh của mình" on storage.objects for select to authenticated
  using (bucket_id = 'cgi-teacher-photos' and exists (
    select 1 from public.cgi_teacher_regs g where g.user_id = auth.uid() and g.photo_path = storage.objects.name));

create or replace function public.cgi_staff_my_photo()
returns text language sql stable security definer set search_path = public as $$
  select photo_path from public.cgi_staff_profile where user_id = auth.uid();
$$;

create or replace function public.cgi_staff_my_photo_set(p_path text)
returns text language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_path is not null and split_part(p_path, '/', 1) <> auth.uid()::text then raise exception 'bad_path' using errcode = '22023'; end if;
  insert into public.cgi_staff_profile (user_id, photo_path) values (auth.uid(), nullif(p_path, ''))
  on conflict (user_id) do update set photo_path = excluded.photo_path, updated_at = now();
  return p_path;
end $$;

create or replace function public.cgi_staff_set_reg_photo(p_reg uuid, p_path text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where id = p_reg for update;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_path is not null and split_part(p_path, '/', 1) not in (coalesce(r.user_id::text, ''), r.id::text) then
    raise exception 'bad_path' using errcode = '22023'; end if;
  update public.cgi_teacher_regs set photo_path = nullif(p_path, ''), updated_at = now() where id = r.id;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.staff_photo', 'cgi_teacher_reg', r.id, jsonb_build_object('photo_path', p_path));
  return jsonb_build_object('id', r.id, 'photo_path', p_path);
end $$;

do $$ declare f text; begin
  foreach f in array array['public.cgi_staff_my_photo()', 'public.cgi_staff_my_photo_set(text)', 'public.cgi_staff_set_reg_photo(uuid, text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
