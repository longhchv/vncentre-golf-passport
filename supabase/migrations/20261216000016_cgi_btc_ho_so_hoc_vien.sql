-- Ban tổ chức (admin + National Tutor) xem hồ sơ học viên đã đăng ký và ảnh đại diện.
-- Không trả số CCCD/hộ chiếu (chỉ quản trị xem ở trang giáo viên).

create or replace function public.cgi_staff_profiles(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', g.id, 'full_name', g.full_name, 'gender', g.gender, 'birth_year', g.birth_year,
      'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
      'department', g.department, 'homeroom', g.homeroom, 'photo_consent', g.photo_consent,
      'status', g.status, 'foc_code', g.foc_code, 'foc_status', g.foc_status,
      'photo_path', g.photo_path, 'vnc', public.cgi_reg_vnc(g.user_id), 'created_at', g.created_at)
      order by g.full_name)
    from public.cgi_teacher_regs g where g.course = p_course and g.status <> 'cancelled'), '[]'::jsonb);
end $$;
revoke all on function public.cgi_staff_profiles(text) from public, anon;
grant execute on function public.cgi_staff_profiles(text) to authenticated;

drop policy if exists "cgi teacher photos: ban tổ chức xem" on storage.objects;
create policy "cgi teacher photos: ban tổ chức xem" on storage.objects for select to authenticated
  using (bucket_id = 'cgi-teacher-photos' and public.cgi_is_staff());
