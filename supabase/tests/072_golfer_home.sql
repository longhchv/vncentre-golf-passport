-- Kiểm thử trang "Của tôi" của golfer người lớn (migration 20261129000001): hồ sơ self, handicap, vòng gần đây, có con.
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.

do $$
declare
  u uuid := gen_random_uuid();
  solo uuid := gen_random_uuid();
  me uuid; kid uuid; g uuid; g2 uuid; mem uuid; club uuid; goal uuid; tour uuid;
  j jsonb;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-golfer@example.test', now()),
    (solo, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-golfer-solo@example.test', now());
  insert into public.students (full_name, birth_year) values ('Test Golfer Adult', 1985) returning id into me;
  insert into public.students (full_name) values ('Test Golfer Kid') returning id into kid;
  insert into public.guardians (user_id, full_name) values (u, 'Test Golfer Adult') returning id into g;
  insert into public.guardians (user_id, full_name) values (solo, 'Test Solo') returning id into g2;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (me, g, 'self', true, true, 'admin', 'active', now()), (kid, g, 'father', true, true, 'admin', 'active', now());

  insert into public.whs_federations (id, name, short, country) values ('zt-home', 'Test Federation', 'TF', 'VN');
  insert into public.whs_clubs (federation_id, name) values ('zt-home', 'CLB Test') returning id into club;
  insert into public.whs_courses (id, name, country, data) values ('zt-home-course', 'Sân Test', 'VN', '{"h": 18}');
  insert into public.whs_members (student_id, federation_id, home_club_id, full_name, gender, status)
  values (me, 'zt-home', club, 'Test Golfer Adult', 'M', 'active') returning id into mem;
  insert into public.whs_rounds (member_id, federation_id, course_id, tee_key, played_on, holes, status, gross, submitted_at) values
    (mem, 'zt-home', 'zt-home-course', 'w', current_date - 3, '18', 'attested', array_fill(5, array[18]), now() - interval '3 days'),
    (mem, 'zt-home', 'zt-home-course', 'w', current_date - 1, '18', 'submitted', array_fill(4, array[18]), now() - interval '1 day'),
    (mem, 'zt-home', 'zt-home-course', 'w', current_date, '18', 'cancelled', null, null);

  -- Tập luyện: một mục tiêu đang theo + 2 buổi; thi đấu: một chặng đã đi với tư cách phụ huynh
  insert into public.training_goals (student_id, hcp_start, hcp_start_source, hcp_target, months, program_id, program_version,
                                     schedule_mode, days_of_week, cursor_week, cursor_day)
  select me, 30, 'self_declared', 20, 6, p.id, 1, 'flexible', '{1,3,5}', 2, 1 from public.training_programs p order by p.sort_order limit 1
  returning id into goal;
  insert into public.training_session_logs (student_id, goal_id, practiced_on, planned_minutes, done_minutes) values
    (me, goal, current_date - 5, 60, 55), (me, goal, current_date - 1, 60, 60);
  insert into public.tournaments (series_id, season_id, stage_no, played_on, venue)
  values ((select id from public.tournament_series where code = 'snag_league'), (select id from public.seasons limit 1), 77, current_date - 10, 'Sân Test')
  returning id into tour;
  insert into public.tournament_results (tournament_id, student_id, participant_kind, raw_name, raw_name_normalized, rank_title_code,
                                         points_participation, points_rank, source)
  values (tour, me, 'parent', 'Test Golfer Adult', 'test golfer adult', 'winner', 50, 300, 'import');

  -- Golfer có con: hồ sơ self, hội viên, 2 vòng (bỏ vòng huỷ), mới nhất trước, có con
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
  j := public.my_golfer_home();
  if (j -> 'self' ->> 'student_id')::uuid <> me or (j -> 'self' ->> 'birth_year')::int <> 1985 then raise exception 'FAIL: hồ sơ self %', j -> 'self'; end if;
  if j -> 'member' ->> 'club' <> 'CLB Test' then raise exception 'FAIL: hội viên %', j -> 'member'; end if;
  if jsonb_array_length(j -> 'rounds') <> 2 or (j -> 'rounds' -> 0 ->> 'gross')::int <> 72 or j -> 'rounds' -> 0 ->> 'course' <> 'Sân Test' then
    raise exception 'FAIL: vòng gần đây %', j -> 'rounds';
  end if;
  if not (j ->> 'has_children')::boolean then raise exception 'FAIL: có con'; end if;
  -- Giai đoạn 2: tập luyện
  if (j -> 'training' ->> 'sessions')::int <> 2 or (j -> 'training' ->> 'minutes')::int <> 115 or (j -> 'training' -> 'goal' ->> 'week')::int <> 2
     or (j -> 'training' -> 'goal' ->> 'hcp_target')::numeric <> 20 or jsonb_array_length(j -> 'training' -> 'recent') <> 2
     or (j -> 'training' -> 'level' ->> 'number')::int <> 1 then
    raise exception 'FAIL: tập luyện %', j -> 'training';
  end if;
  -- Giai đoạn 3: thi đấu (kết quả với tư cách phụ huynh vẫn hiện)
  if jsonb_array_length(j -> 'competition' -> 'results') <> 1 or (j -> 'competition' -> 'results' -> 0 ->> 'stage_no')::int <> 77
     or j -> 'competition' -> 'results' -> 0 ->> 'kind' <> 'parent' or j -> 'competition' -> 'results' -> 0 ->> 'title_vi' is null
     or (j -> 'competition' -> 'results' -> 0 ->> 'points')::int <> 350 then
    raise exception 'FAIL: thi đấu %', j -> 'competition';
  end if;

  -- Tài khoản chưa có hồ sơ self: self trống, không có con
  perform set_config('request.jwt.claims', json_build_object('sub', solo, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', solo::text, true);
  j := public.my_golfer_home();
  if j -> 'self' <> 'null'::jsonb or (j ->> 'has_children')::boolean or jsonb_array_length(j -> 'rounds') <> 0 then
    raise exception 'FAIL: tài khoản chưa có hồ sơ %', j;
  end if;

  raise exception 'ALL_OK';
end $$;
