-- Danh sách Tutor/ekip để in thẻ: lấy cả mã VNC chưa gắn tài khoản (hồ sơ tạo từ sự kiện), tên lấy từ hồ sơ golfer.
create or replace function public.cgi_staff_people()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((
    with codes as (
      select upper(c) as code, case when s.key = 'cgi_tutor.codes' then 'tutor' else 'ekip' end as role
        from public.app_settings s, jsonb_array_elements_text(s.value) c where s.key in ('cgi_tutor.codes', 'cgi_staff.codes')),
    by_code as (
      select distinct on (st.student_code) st.student_code as vnc, cd.role, st.full_name as sname,
             (select gu.user_id from public.student_guardians sg join public.guardians gu on gu.id = sg.guardian_id
               where sg.student_id = st.id and sg.relationship = 'self' and sg.deleted_at is null and gu.user_id is not null limit 1) as user_id
        from codes cd join public.students st on upper(st.student_code) = cd.code and st.deleted_at is null
       order by st.student_code, case cd.role when 'tutor' then 0 else 1 end),
    by_email as (
      select (select s2.student_code from public.student_guardians sg join public.guardians gu on gu.id = sg.guardian_id
                join public.students s2 on s2.id = sg.student_id
               where gu.user_id = u.id and sg.relationship = 'self' and sg.deleted_at is null limit 1) as vnc,
             'ekip'::text as role, null::text as sname, u.id as user_id
        from auth.users u, public.app_settings s, jsonb_array_elements_text(s.value) c
       where s.key = 'cgi_staff.email_md5' and c = md5(lower(btrim(u.email)))),
    allp as (
      select * from by_code
      union all
      select * from by_email e where e.vnc is null or not exists (select 1 from by_code b where b.vnc = e.vnc))
    select jsonb_agg(jsonb_build_object('user_id', a.user_id, 'vnc', a.vnc, 'role', a.role,
             'name', coalesce(nullif(p.full_name, ''), a.sname, p.email), 'photo_path', sp.photo_path)
             order by case a.role when 'tutor' then 0 else 1 end, coalesce(p.full_name, a.sname))
      from allp a left join public.profiles p on p.user_id = a.user_id
      left join public.cgi_staff_profile sp on sp.user_id = a.user_id), '[]'::jsonb);
end $$;
