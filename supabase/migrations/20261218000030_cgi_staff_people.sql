-- Danh sách Tutor và ekip ban tổ chức (để in thẻ cả lớp). Chỉ ban tổ chức gọi được.
create or replace function public.cgi_staff_people()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((
    with self_code as (
      select gu.user_id, s.student_code
        from public.students s
        join public.student_guardians sg on sg.student_id = s.id and sg.relationship = 'self' and sg.deleted_at is null
        join public.guardians gu on gu.id = sg.guardian_id
       where gu.user_id is not null),
    by_code as (
      select sc.user_id, sc.student_code, case when s.key = 'cgi_tutor.codes' then 'tutor' else 'ekip' end as role
        from public.app_settings s, jsonb_array_elements_text(s.value) c, self_code sc
       where s.key in ('cgi_tutor.codes', 'cgi_staff.codes') and upper(c) = upper(sc.student_code)),
    by_email as (
      select u.id as user_id, (select sc.student_code from self_code sc where sc.user_id = u.id limit 1) as student_code, 'ekip' as role
        from auth.users u, public.app_settings s, jsonb_array_elements_text(s.value) c
       where s.key = 'cgi_staff.email_md5' and c = md5(lower(btrim(u.email)))),
    allp as (
      select distinct on (user_id) user_id, student_code, role from (select * from by_code union all select * from by_email) x
       order by user_id, case role when 'tutor' then 0 else 1 end)
    select jsonb_agg(jsonb_build_object('user_id', a.user_id, 'vnc', a.student_code, 'role', a.role,
             'name', coalesce(nullif(p.full_name, ''), p.email), 'photo_path', sp.photo_path)
             order by case a.role when 'tutor' then 0 else 1 end, p.full_name)
      from allp a left join public.profiles p on p.user_id = a.user_id
      left join public.cgi_staff_profile sp on sp.user_id = a.user_id), '[]'::jsonb);
end $$;
revoke all on function public.cgi_staff_people() from public, anon;
grant execute on function public.cgi_staff_people() to authenticated;
