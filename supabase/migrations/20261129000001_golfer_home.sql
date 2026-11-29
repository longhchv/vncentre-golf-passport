-- Golfer người lớn — giai đoạn 1: trang "Của tôi" (anh Long, 29/11/2026).
-- Hồ sơ golfer của chính tài khoản (quan hệ self, whs_own_student): mã VNC, handicap hiện tại (whs_current_index), các vòng
-- gần đây trên app Handicap (whs_rounds), và có con không (để hiện nút chuyển "Của tôi" / "Các con").
-- Chỉ thêm một hàm đọc. Dữ liệu handicap thuộc app Handicap dùng chung máy chủ (hdcp.vncentre.net), không sửa.

create or replace function public.my_golfer_home()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_self uuid := public.whs_own_student();
  s public.students;
  v_hi jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if exists (select 1 from public.student_accounts a where a.user_id = auth.uid() and a.is_active) then
    v_self := null;   -- tài khoản con (/me) không dùng trang này
  end if;
  select * into s from public.students where id = v_self;
  select to_jsonb(x) into v_hi from public.whs_current_index(v_self) x limit 1;
  return jsonb_build_object(
    'self', case when s.id is not null then jsonb_build_object(
      'student_id', s.id, 'full_name', s.full_name, 'student_code', s.student_code, 'avatar_url', s.avatar_url,
      'birth_year', coalesce(s.birth_year, extract(year from s.date_of_birth)::int)) end,
    'handicap', v_hi,
    'member', (select jsonb_build_object('federation_id', m.federation_id, 'status', m.status, 'club', c.name)
               from public.whs_members m left join public.whs_clubs c on c.id = m.home_club_id
               where m.student_id = s.id and m.status in ('active', 'pending', 'suspended')
               order by m.created_at limit 1),
    'rounds', coalesce((select jsonb_agg(r order by r ->> 'played_on' desc, r ->> 'submitted_at' desc) from (
        select jsonb_build_object('id', r.id, 'played_on', r.played_on, 'course', co.name, 'holes', r.holes, 'type', r.type,
               'status', r.status, 'submitted_at', r.submitted_at,
               'gross', (select sum(g) from unnest(r.gross) g)) as r
        from public.whs_rounds r
        join public.whs_members m on m.id = r.member_id
        left join public.whs_courses co on co.id = r.course_id
        where m.student_id = s.id and r.status in ('submitted', 'attested', 'disputed')
        order by r.played_on desc, r.submitted_at desc nulls last
        limit 10) z), '[]'),
    'has_children', exists (
      select 1 from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
      join public.students st on st.id = sg.student_id
      where g.user_id = auth.uid() and g.deleted_at is null and sg.deleted_at is null and sg.status in ('active', 'pending_confirmation')
        and sg.relationship <> 'self' and st.deleted_at is null and st.merged_into_student_id is null));
end $$;

revoke execute on function public.my_golfer_home() from public, anon;
grant execute on function public.my_golfer_home() to authenticated;
