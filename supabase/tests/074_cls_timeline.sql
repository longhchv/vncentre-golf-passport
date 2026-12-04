-- Kiểm thử cổng trả mốc golf cho web Lãnh sự (migration 20261129200001, spec 34).
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.

do $$
declare
  r jsonb; p jsonb; items jsonb;
  st uuid; vcode text; kid uuid; kid_code text;
  ser uuid; sea uuid; t1 uuid; tpl uuid; l1 uuid;
begin
  -- Hồ sơ người lớn tự chơi (cấp qua cổng Lãnh sự → có liên kết 'self')
  r := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-tl-1', 'full_name', 'Test Tl Đỗ Văn Mốc',
         'contact', 'test-tl-a@example.test', 'birth_year', 1950));
  st := (r ->> 'student_id')::uuid; vcode := r ->> 'student_code';

  -- Hồ sơ trẻ em (không có liên kết self)
  insert into public.students (full_name) values ('Test Tl Con Nhỏ') returning id, student_code into kid, kid_code;

  -- Dữ liệu golf
  select id into ser from public.tournament_series where code = 'snag_league';
  insert into public.seasons (code, name_vi, name_en, start_date, end_date) values ('test-tl', 'Mùa thử', 'Test season', '2099-01-01', '2099-12-31') returning id into sea;
  insert into public.tournaments (series_id, season_id, stage_no, played_on, venue) values (ser, sea, 71, '2099-03-28', 'Sân thử') returning id into t1;
  insert into public.tournament_results (tournament_id, student_id, raw_name, rank_title_raw, to_par, points_participation, source)
    values (t1, st, 'Test Tl Đỗ Văn Mốc', 'Nhất bảng', 3, 50, 'import');
  insert into public.tournament_results (tournament_id, student_id, raw_name, points_participation, source)
    values (t1, kid, 'Test Tl Con Nhỏ', 50, 'import');
  select id into tpl from public.certificate_templates limit 1;
  insert into public.certificates (student_id, template_id, type, title_vi, data, issued_at) values (st, tpl, 'course_completion', 'Hoàn thành khoá SNAG cơ bản', '{}', '2099-02-01');
  insert into public.certificates (student_id, template_id, type, title_vi, data, status, revoked_reason) values (st, tpl, 'course_completion', 'Chứng chỉ đã thu hồi', '{}', 'revoked', 'thử');
  select id into l1 from public.levels where number = 1 limit 1;
  insert into public.level_records (student_id, level_id, status, completed_at, source, approval_status) values (st, l1, 'completed', '2099-02-15', 'admin', 'approved');
  insert into public.course_history (student_id, course_name, academic_year_text, sessions_count, source, status) values (st, 'Golf người lớn K1', '2098-2099', 8, 'admin', 'approved');
  insert into public.course_history (student_id, course_name, source, status) values (st, 'Khoá chờ duyệt', 'admin', 'pending_review');

  -- 1. Đủ điều kiện: trả giải đấu, chứng chỉ còn hiệu lực, level, khoá học đã duyệt
  r := public.cls_timeline(jsonb_build_object('people', jsonb_build_array(jsonb_build_object('code', lower(vcode), 'full_name', 'test tl do  van moc'))));
  p := r -> 'people' -> 0;
  if p ->> 'status' <> 'ok' then raise exception 'FAIL: trạng thái %', r; end if;
  items := p -> 'items';
  if jsonb_array_length(items) <> 4 then raise exception 'FAIL: số mốc % (mong đợi 4): %', jsonb_array_length(items), items; end if;
  if not exists (select 1 from jsonb_array_elements(items) x where x ->> 'kind' = 'giai_dau' and x ->> 'detail' like '%Nhất bảng%+3%' and x ->> 'place' = 'Sân thử') then raise exception 'FAIL: giải đấu %', items; end if;
  if exists (select 1 from jsonb_array_elements(items) x where x ->> 'title' in ('Chứng chỉ đã thu hồi', 'Khoá chờ duyệt')) then raise exception 'FAIL: lọt dữ liệu chưa duyệt / đã thu hồi'; end if;
  if not exists (select 1 from jsonb_array_elements(items) x where x ->> 'ref' like 'lv:%' and (x ->> 'year')::int = 2099) then raise exception 'FAIL: level'; end if;
  if not exists (select 1 from jsonb_array_elements(items) x where x ->> 'ref' like 'ch:%' and (x ->> 'year')::int = 2098) then raise exception 'FAIL: khoá học'; end if;

  -- 2. Ẩn tên trên bảng giải → không trả giải đấu
  update public.students set league_name_hidden = true where id = st;
  r := public.cls_timeline(jsonb_build_object('people', jsonb_build_array(jsonb_build_object('code', vcode, 'full_name', 'Test Tl Đỗ Văn Mốc'))));
  if exists (select 1 from jsonb_array_elements(r -> 'people' -> 0 -> 'items') x where x ->> 'kind' = 'giai_dau') then raise exception 'FAIL: ẩn tên vẫn trả giải'; end if;

  -- 3. Sai tên → không trả gì
  r := public.cls_timeline(jsonb_build_object('people', jsonb_build_array(jsonb_build_object('code', vcode, 'full_name', 'Người Khác'))));
  if r -> 'people' -> 0 ->> 'status' <> 'name_mismatch' or jsonb_array_length(r -> 'people' -> 0 -> 'items') <> 0 then raise exception 'FAIL: sai tên %', r; end if;

  -- 4. Hồ sơ trẻ em → không trả
  r := public.cls_timeline(jsonb_build_object('people', jsonb_build_array(jsonb_build_object('code', kid_code, 'full_name', 'Test Tl Con Nhỏ'))));
  if r -> 'people' -> 0 ->> 'status' <> 'not_adult' then raise exception 'FAIL: trẻ em %', r; end if;

  -- 5. Mã không có
  r := public.cls_timeline(jsonb_build_object('people', jsonb_build_array(jsonb_build_object('code', 'VNC-999999999', 'full_name', 'X'))));
  if r -> 'people' -> 0 ->> 'status' <> 'not_found' then raise exception 'FAIL: không có mã %', r; end if;

  -- 6. Thiếu danh sách
  r := public.cls_timeline('{}'::jsonb);
  if r ->> 'error' <> 'people_required' then raise exception 'FAIL: thiếu danh sách %', r; end if;

  -- 7. Quyền: chỉ service_role
  if has_function_privilege('authenticated', 'public.cls_timeline(jsonb)', 'execute') or has_function_privilege('anon', 'public.cls_timeline(jsonb)', 'execute') then
    raise exception 'FAIL: quyền gọi hàm';
  end if;

  raise exception 'ALL_OK';
end $$;
