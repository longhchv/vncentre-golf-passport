-- Golfer người lớn (anh Long, 29/11/2026) — trang "Của tôi" (docs/spec/32-golfer-nguoi-lon.md):
--   · Giai đoạn 1: hồ sơ golfer của chính tài khoản (quan hệ self, whs_own_student): mã VNC, handicap hiện tại
--     (whs_current_index), các vòng gần đây trên app Handicap (whs_rounds), có con không (nút chuyển "Của tôi" / "Các con").
--   · Giai đoạn 2 (khoá training): level, mục tiêu tập luyện đang theo (chương trình, tiến độ giáo án), số buổi / phút,
--     các buổi tập gần đây, thẻ thử thách đã đạt.
--   · Giai đoạn 3 (khoá competition): các giải đã đi (mọi loại người tham dự: học viên, phụ huynh, thầy cô), kết quả, điểm;
--     thứ hạng mùa SNAG Golf League (nếu có); số vòng giải trên app Handicap.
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
    'training', case when s.id is not null then jsonb_build_object(
      'enabled', coalesce(public.training_enabled(), false),
      'level', (select jsonb_build_object('number', l.number, 'name_vi', l.name_vi, 'name_en', l.name_en)
                from public.levels l where l.id = s.current_level_id),
      'goal', (select jsonb_build_object('program_vi', p.name_vi, 'program_en', p.name_en, 'hcp_start', g.hcp_start,
                 'hcp_target', g.hcp_target, 'months', g.months, 'start_date', g.start_date,
                 'week', g.cursor_week, 'day', g.cursor_day, 'weeks', p.weeks, 'days_per_week', p.days_per_week,
                 'progress', round(least(1, ((g.cursor_week - 1) * p.days_per_week + (g.cursor_day - 1))::numeric
                                            / nullif(p.weeks * p.days_per_week, 0)) * 100))
               from public.training_goals g join public.training_programs p on p.id = g.program_id
               where g.student_id = s.id and g.status = 'active' limit 1),
      'sessions', (select count(*) from public.training_session_logs x where x.student_id = s.id),
      'minutes', (select coalesce(round(sum(x.done_minutes)), 0) from public.training_session_logs x where x.student_id = s.id),
      'sessions_30d', (select count(*) from public.training_session_logs x
                       where x.student_id = s.id and x.practiced_on >= public.vn_today() - 30),
      'recent', coalesce((select jsonb_agg(jsonb_build_object('practiced_on', x.practiced_on, 'done_minutes', x.done_minutes,
                            'planned_minutes', x.planned_minutes, 'note', x.note) order by x.practiced_on desc)
                          from (select * from public.training_session_logs where student_id = s.id
                                order by practiced_on desc, created_at desc limit 5) x), '[]'),
      'cards_passed', (select count(distinct r.challenge_id) from public.training_challenge_results r
                       where r.student_id = s.id and r.status in ('passed', 'approved')),
      'cards_recent', coalesce((select jsonb_agg(jsonb_build_object('title_vi', c.title_vi, 'title_en', c.title_en, 'on', z.at) order by z.at desc)
                          from (select r.challenge_id, max(r.created_at) as at from public.training_challenge_results r
                                where r.student_id = s.id and r.status in ('passed', 'approved')
                                group by r.challenge_id order by max(r.created_at) desc limit 3) z
                          join public.training_challenges c on c.id = z.challenge_id), '[]')) end,
    'competition', case when s.id is not null then jsonb_build_object(
      'results', coalesce((select jsonb_agg(x order by x ->> 'played_on' desc) from (
          select jsonb_build_object('series_vi', ts.name_vi, 'series_en', ts.name_en, 'season', se.code, 'stage_no', t.stage_no,
                 'played_on', t.played_on, 'venue', t.venue, 'kind', r.participant_kind, 'group', r.group_name, 'to_par', r.to_par,
                 'title_vi', rk.name_vi, 'title_en', rk.name_en, 'culture_vi', cu.name_vi, 'culture_en', cu.name_en,
                 'points', r.points_total) as x
          from public.tournament_results r
          join public.tournaments t on t.id = r.tournament_id and t.deleted_at is null
          join public.tournament_series ts on ts.id = t.series_id
          join public.seasons se on se.id = t.season_id
          left join public.tournament_point_rules rk on rk.series_id = t.series_id and rk.code = r.rank_title_code
          left join public.tournament_point_rules cu on cu.series_id = t.series_id and cu.code = r.culture_award_code
          where r.student_id = s.id
          order by t.played_on desc limit 30) z), '[]'),
      'standing', (select jsonb_build_object('season', se.code, 'season_vi', se.name_vi, 'season_en', se.name_en,
                     'total_points', l.total_points, 'rank', l.rank, 'tied', l.tied, 'players', l.players)
                   from public.league_standings l join public.seasons se on se.id = l.season_id
                   where l.series_id = public.league_series_id() and l.student_id = s.id
                   order by se.start_date desc limit 1),
      'whs_competition_rounds', (select count(*) from public.whs_rounds r join public.whs_members m on m.id = r.member_id
                                 where m.student_id = s.id and r.type = 'competition' and r.status in ('submitted', 'attested'))) end,
    'has_children', exists (
      select 1 from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
      join public.students st on st.id = sg.student_id
      where g.user_id = auth.uid() and g.deleted_at is null and sg.deleted_at is null and sg.status in ('active', 'pending_confirmation')
        and sg.relationship <> 'self' and st.deleted_at is null and st.merged_into_student_id is null));
end $$;

revoke execute on function public.my_golfer_home() from public, anon;
grant execute on function public.my_golfer_home() to authenticated;
