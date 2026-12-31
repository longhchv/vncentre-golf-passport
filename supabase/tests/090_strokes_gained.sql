-- Kiểm thử Phân tích thành tích (migration 20261231000046). Thành công thì raise 'ALL_OK' để huỷ mọi dữ liệu thử.
do $$
declare
  dad uuid := gen_random_uuid(); mum uuid := gen_random_uuid(); dad2 uuid := gen_random_uuid(); adm uuid := gen_random_uuid();
  a uuid; b uuid; g uuid; r uuid := gen_random_uuid(); ok boolean; code text; u uuid;
  hs jsonb := (select jsonb_agg(jsonb_build_object('par', 4, 'len', 300, 'pos', '[]'::jsonb, 'onGreen', true, 'fp', 10, 'putts', 2)) from generate_series(1, 9));
begin
  foreach u in array array[dad, mum, dad2, adm] loop
    insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
    values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-sg-' || u || '@example.test', now());
  end loop;
  insert into public.user_roles (user_id, role) values (adm, 'admin');
  insert into public.students (full_name) values ('Test SG A') returning id into a;
  insert into public.students (full_name) values ('Test SG B') returning id into b;
  insert into public.guardians (user_id, full_name) values (dad, 'Dad') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at) values (a, g, 'father', true, true, 'admin', 'active', now());
  insert into public.guardians (user_id, full_name) values (mum, 'Mum') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at) values (a, g, 'mother', false, false, 'admin', 'active', now());
  insert into public.guardians (user_id, full_name) values (dad2, 'Dad 2') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at) values (b, g, 'father', true, true, 'admin', 'active', now());
  select regexp_replace(student_code, '\D', '', 'g') into code from public.students where id = a;
  if public.vnc_student_id(code) is distinct from a then raise exception 'FAIL: không tra được mã VNC của hồ sơ thử (%)', code; end if;
  update public.app_settings set value = '"beta"' where key = 'sg.visibility';
  update public.app_settings set value = jsonb_build_array(code) where key = 'sg.beta_codes';

  -- Bố của hồ sơ dùng thử: nhập, sửa, đặt mốc; gửi lại không tạo trùng
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  if public.sg_home(a) ->> 'access' is distinct from 'edit' then raise exception 'FAIL: bố không vào được'; end if;
  perform public.sg_round_save(a, jsonb_build_object('id', r, 'played_on', current_date, 'course', 'Sân thử', 'holes', hs));
  perform public.sg_round_save(a, jsonb_build_object('id', r, 'played_on', current_date, 'course', 'Sân thử 2', 'kind', 'tournament', 'holes', hs));
  perform public.sg_goal_set(a, 10);
  if jsonb_array_length(public.sg_home(a) -> 'rounds') <> 1 or public.sg_home(a) #>> '{rounds,0,course}' <> 'Sân thử 2' or (public.sg_home(a) ->> 'target_hcp')::numeric <> 10 then
    raise exception 'FAIL: lưu hoặc sửa vòng sai'; end if;
  if public.sg_home(b) is not null then raise exception 'FAIL: thấy hồ sơ bạn khác'; end if;
  ok := false;
  begin perform public.sg_round_save(a, jsonb_build_object('id', gen_random_uuid(), 'played_on', current_date, 'holes', '[]'::jsonb)); exception when check_violation then ok := true; end;
  if not ok then raise exception 'FAIL: nhận vòng rỗng'; end if;
  ok := false;
  begin perform 1 from public.sg_rounds; exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL: đọc thẳng bảng'; end if;
  execute 'reset role';

  -- Mẹ không có quyền quản lý: chỉ xem
  perform set_config('request.jwt.claims', json_build_object('sub', mum, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', mum::text, true);
  execute 'set local role authenticated';
  if public.sg_home(a) ->> 'access' is distinct from 'view' then raise exception 'FAIL: người giám hộ chỉ xem'; end if;
  ok := false;
  begin perform public.sg_round_delete(r); exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL: người chỉ xem xoá được vòng'; end if;
  execute 'reset role';

  -- Gia đình ngoài danh sách thử: ẩn khi beta, hiện khi all; không ghi đè được vòng của bạn khác
  perform set_config('request.jwt.claims', json_build_object('sub', dad2, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad2::text, true);
  execute 'set local role authenticated';
  if public.sg_home(b) is not null then raise exception 'FAIL: beta mà gia đình khác đã thấy'; end if;
  execute 'reset role';
  update public.app_settings set value = '"all"' where key = 'sg.visibility';
  execute 'set local role authenticated';
  if public.sg_home(b) ->> 'access' is distinct from 'edit' then raise exception 'FAIL: bật all mà chưa thấy'; end if;
  if public.sg_home(a) is not null then raise exception 'FAIL: all mà thấy hồ sơ bạn khác'; end if;
  ok := false;
  begin perform public.sg_round_save(b, jsonb_build_object('id', r, 'played_on', current_date, 'holes', hs)); exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL: ghi đè vòng của bạn khác'; end if;
  execute 'reset role';

  -- Tắt: phụ huynh mất, admin vẫn vào được
  update public.app_settings set value = '"off"' where key = 'sg.visibility';
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  if public.sg_home(a) is not null then raise exception 'FAIL: tắt mà vẫn thấy'; end if;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.sg_home(a) -> 'rounds') <> 1 then raise exception 'FAIL: admin không thấy'; end if;
  perform public.sg_round_delete(r);
  if jsonb_array_length(public.sg_home(a) -> 'rounds') <> 0 then raise exception 'FAIL: xoá vòng'; end if;
  execute 'reset role';
  raise exception 'ALL_OK';
end $$;
