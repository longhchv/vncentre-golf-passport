-- Kiểm thử nối app game (migration 20261230000042, spec 40). Khối DO kết thúc bằng 'ALL_OK' để huỷ dữ liệu thử.
do $$
declare
  u1 uuid := gen_random_uuid(); u2 uuid := gen_random_uuid(); g1 uuid; g2 uuid; s1 uuid; s2 uuid; r jsonb; dev uuid; f text; lv uuid;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (u1, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-game-1@example.test', now()),
    (u2, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-game-2@example.test', now());
  insert into public.profiles (user_id, full_name) values (u1, 'Test Game Me A'), (u2, 'Test Game Me B') on conflict (user_id) do nothing;
  insert into public.guardians (user_id, full_name, email) values (u1, 'Test Game Me A', 'test-game-1@example.test') returning id into g1;
  insert into public.guardians (user_id, full_name, email) values (u2, 'Test Game Me B', 'test-game-2@example.test') returning id into g2;
  insert into public.students (full_name) values ('Test Game Vu Con A') returning id into s1;
  insert into public.students (full_name) values ('Test Game Vu Con B') returning id into s2;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (s1, g1, 'mother', true, true, 'admin', 'active', now()), (s2, g2, 'mother', true, true, 'admin', 'active', now());

  select current_level_id into lv from public.students where id = s1;

  -- 1. Xin mã, chưa ai đồng ý thì chờ
  r := public.game_link_start('ABCD2345', 'poll-a', 'iPhone thu'); if (r ->> 'ok')::boolean is not true then raise exception 'FAIL: start %', r; end if;
  if public.game_link_start('ABCD2345', 'poll-z', '') ->> 'error' <> 'retry' then raise exception 'FAIL: trùng mã'; end if;
  if public.game_link_poll('poll-a', 'tok-a') ->> 'status' <> 'wait' then raise exception 'FAIL: phải chờ'; end if;
  if public.game_link_poll('sai', 'tok-x') ->> 'status' <> 'expired' then raise exception 'FAIL: poll sai'; end if;

  -- 2. Bố mẹ khác không nối được con người ta; đúng bố mẹ thì được
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u2::text, true);
  execute 'set local role authenticated';
  begin perform public.game_link_approve('ABCD2345', s1); raise exception 'FAIL: người lạ nối được'; exception when insufficient_privilege then null; end;
  if jsonb_array_length(public.game_my_people()) <> 1 then raise exception 'FAIL: thấy con người khác %', public.game_my_people(); end if;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u1::text, true);
  execute 'set local role authenticated';
  if public.game_link_info('abcd-2345') ->> 'label' <> 'iPhone thu' then raise exception 'FAIL: xem mã'; end if;
  r := public.game_link_approve('abcd-2345', s1); if (r ->> 'ok')::boolean is not true then raise exception 'FAIL: đồng ý %', r; end if;
  if public.game_link_approve('ABCD2345', s1) ->> 'error' <> 'code_invalid' then raise exception 'FAIL: dùng lại mã'; end if;
  execute 'reset role';
  r := public.game_link_poll('poll-a', 'tok-a');
  if r ->> 'status' <> 'ok' or r ->> 'code' not like 'VNC-%' or r ->> 'name' <> 'A' then raise exception 'FAIL: nhận khoá %', r; end if;
  if public.game_link_poll('poll-a', 'tok-b') ->> 'status' <> 'expired' then raise exception 'FAIL: nhận khoá hai lần'; end if;

  -- 3. Mã quá hạn
  perform public.game_link_start('ZZZZ2345', 'poll-c', ''); update public.game_link_codes set expires_at = now() - interval '1 minute' where code = 'ZZZZ2345';
  if public.game_link_poll('poll-c', 'tok-c') ->> 'status' <> 'expired' then raise exception 'FAIL: mã quá hạn'; end if;

  -- 4. Máy thứ hai của cùng bạn
  perform public.game_link_start('MNPQ2345', 'poll-d', 'iPad'); perform public.game_link_approve('MNPQ2345', s1); perform public.game_link_poll('poll-d', 'tok-d');

  -- 5. Lưu nhân vật: bản mới ghi được, bản cũ bị trả về bản trên máy chủ
  r := public.game_sync('tok-a', '{"saves":{"knight":{"base":0,"data":{"xp":10}}}}'); if r #>> '{saves,knight,rev}' <> '1' then raise exception 'FAIL: lưu lần đầu %', r; end if;
  r := public.game_sync('tok-d', '{"saves":{"knight":{"base":0,"data":{"xp":3}}}}'); if r #>> '{saves,knight,data,xp}' <> '10' then raise exception 'FAIL: máy hai phải nhận bản cũ %', r; end if;
  r := public.game_sync('tok-d', '{"saves":{"knight":{"base":1,"data":{"xp":13}}}}'); if r #>> '{saves,knight,rev}' <> '2' then raise exception 'FAIL: ghi sau khi gộp %', r; end if;
  r := public.game_sync('tok-a', '{"saves":{"knight":{"base":1}}}'); if r #>> '{saves,knight,data,xp}' <> '13' then raise exception 'FAIL: máy một nhận bản mới %', r; end if;
  r := public.game_sync('tok-a', '{"saves":{"knight":{"base":2}}}'); if r #> '{saves,knight,data}' is not null then raise exception 'FAIL: đã mới nhất thì không gửi lại'; end if;

  -- 6. Kỷ lục chỉ tốt lên, cả hai chiều
  perform public.game_sync('tok-a', '{"records":[{"g":"xo","k":"0-15","v":5},{"g":"mi","k":"a","v":12,"low":true},{"g":"SAI!","k":"a","v":1}]}');
  r := public.game_sync('tok-d', '{"records":[{"g":"xo","k":"0-15","v":4},{"g":"mi","k":"a","v":9,"low":true}]}');
  if jsonb_array_length(r -> 'records') <> 2 or (select score from public.game_records where student_id = s1 and game = 'xo') <> 5
     or (select score from public.game_records where student_id = s1 and game = 'mi') <> 9 then raise exception 'FAIL: kỷ lục %', r; end if;

  -- 7. Số liệu ngày: gửi lại không cộng đôi, hai máy thì cộng; số vô lý bị kẹp
  for i in 1..3 loop perform public.game_sync('tok-a', jsonb_build_object('days', jsonb_build_array(jsonb_build_object('d', current_date, 's', 20, 'h', 12, 'a', 5, 'c', 9)))); end loop;
  perform public.game_sync('tok-d', jsonb_build_object('days', jsonb_build_array(jsonb_build_object('d', current_date, 's', 10, 'h', 99), jsonb_build_object('d', '2020-01-01', 's', 5), jsonb_build_object('d', '2026-99-99', 's', 5)),
    'prof', '{"nick":"Sóc Nhanh","level":7,"title":"Lính gác thành","stars":4}'::jsonb));
  perform public.game_sync('tok-a', '{"prof":{"nick":"Sóc Nhanh","level":3,"title":"Tân binh","stars":2}}');
  r := public.game_summary(s1);
  if (r ->> 'shots7')::int <> 30 or (r ->> 'hits7')::int <> 22 or (r ->> 'answers7')::int <> 5 or (r ->> 'correct7')::int <> 5 or (r ->> 'days7')::int <> 1 or (r ->> 'level')::int <> 7 or r ->> 'title' <> 'Lính gác thành' then raise exception 'FAIL: tổng kết %', r; end if;

  -- 8. Không đụng level thật; ngắt máy thì khoá chết
  if (select current_level_id from public.students where id = s1) is distinct from lv then raise exception 'FAIL: level bị đổi'; end if;
  select id into dev from public.game_devices where token_hash = 'tok-d';
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u2::text, true);
  begin perform public.game_device_revoke(dev); raise exception 'FAIL: người lạ ngắt được'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u1::text, true);
  perform public.game_device_revoke(dev);
  if public.game_sync('tok-d', '{}') ->> 'error' <> 'unlinked' then raise exception 'FAIL: khoá đã ngắt vẫn dùng được'; end if;
  perform public.game_unlink('tok-a'); if public.game_sync('tok-a', '{}') ->> 'error' <> 'unlinked' then raise exception 'FAIL: tự ngắt'; end if;

  -- 9. Quyền: khách và người đăng nhập không gọi được hàm nội bộ, không đọc được bảng; người ngoài không xem được bảng lớp
  foreach f in array array['public.game_sync(text, jsonb)', 'public.game_link_poll(text, text)', 'public.game_summary(uuid)', 'public.game_link_start(text, text, text)', 'public.game_student(uuid)'] loop
    if has_function_privilege('authenticated', f, 'execute') or has_function_privilege('anon', f, 'execute') then raise exception 'FAIL: % mở quá rộng', f; end if;
  end loop;
  if has_function_privilege('anon', 'public.game_my_people()', 'execute') or has_table_privilege('authenticated', 'public.game_devices', 'select') or has_table_privilege('anon', 'public.game_saves', 'select') then raise exception 'FAIL: quyền bảng'; end if;
  begin perform public.game_class_board(gen_random_uuid()); raise exception 'FAIL: người ngoài xem bảng lớp'; exception when insufficient_privilege then null; end;
  raise exception 'ALL_OK';
end $$;
