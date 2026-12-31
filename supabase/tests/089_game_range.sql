-- Kiểm thử lịch sử Driving Range (migration 20261231000043, spec 40). Kết thúc bằng 'ALL_OK' để huỷ dữ liệu thử.
do $$
declare u1 uuid := gen_random_uuid(); u2 uuid := gen_random_uuid(); g1 uuid; s1 uuid; r jsonb; q jsonb; f text;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (u1, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-range-1@example.test', now()),
    (u2, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-range-2@example.test', now());
  insert into public.profiles (user_id, full_name) values (u1, 'Test Range A'), (u2, 'Test Range B') on conflict (user_id) do nothing;
  insert into public.guardians (user_id, full_name, email) values (u1, 'Test Range A', 'test-range-1@example.test') returning id into g1;
  insert into public.students (full_name) values ('Test Range Con') returning id into s1;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at) values (s1, g1, 'mother', true, true, 'admin', 'active', now());
  insert into public.game_devices (student_id, token_hash, label) values (s1, 'rg-a', 'iPhone'), (s1, 'rg-b', 'iPad');
  q := jsonb_build_object('d', current_date, 'src', 'mevo', 'b', 'golf', 'c', 'i7', 'tg', 100, 'n', 20, 'h', 12, 'ca', 98, 'lo', 80, 'hi', 110, 'mi', 7, 'la', -3, 'bs', 90, 't0', 1798600000, 't1', 1798603600);
  for i in 1..3 loop r := public.game_range_sync('rg-a', jsonb_build_array(q), false); end loop; if r ? 'rows' or (r ->> 'ok')::boolean is not true then raise exception 'FAIL: gửi %', r; end if;
  if (select shots from public.game_range where student_id = s1) <> 20 then raise exception 'FAIL: cộng đôi'; end if;
  r := public.game_range_sync('rg-b', jsonb_build_array(q || '{"n":10,"h":99,"ca":110}', q || '{"c":"dr","tg":0,"h":5}', q || '{"src":"try"}', q || '{"d":"2020-01-01"}', q || '{"c":"X!"}', '5'::jsonb), true);
  if jsonb_array_length(r -> 'rows') <> 1 or r #>> '{rows,0,n}' <> '20' then raise exception 'FAIL: phải chỉ nhận của máy khác %', r; end if;
  if (select count(*) from public.game_range where student_id = s1) <> 3 or (select hits from public.game_range where student_id = s1 and club = 'dr') <> 0 then raise exception 'FAIL: lọc dòng sai'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u1, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u1::text, true);
  r := public.game_range_history(s1); select e into q from jsonb_array_elements(r -> 'rows') e where e ->> 'c' = 'i7';
  if q ->> 'n' <> '30' or q ->> 'h' <> '22' or (q ->> 'ca')::numeric <> 102 or q ->> 'dv' <> 'iPad, iPhone' then raise exception 'FAIL: gộp hai máy %', q; end if;
  perform public.game_range_sync('rg-b', jsonb_build_array(jsonb_build_object('d', current_date, 'src', 'mevo', 'b', 'golf', 'c', 'dr', 'tg', 0, 'n', 0)), false);
  if exists (select 1 from public.game_range where student_id = s1 and club = 'dr') then raise exception 'FAIL: xoá dòng'; end if;
  if public.game_range_sync('sai', '[]', true) ->> 'error' <> 'unlinked' then raise exception 'FAIL: khoá sai'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true); perform set_config('request.jwt.claim.sub', u2::text, true);
  begin perform public.game_range_history(s1); raise exception 'FAIL: người lạ xem được'; exception when insufficient_privilege then null; end;
  foreach f in array array['public.game_range_sync(text, jsonb, boolean)', 'public.game_range_rows(uuid, int, uuid)'] loop if has_function_privilege('authenticated', f, 'execute') or has_function_privilege('anon', f, 'execute') then raise exception 'FAIL: % mở quá rộng', f; end if; end loop;
  if has_function_privilege('anon', 'public.game_range_history(uuid)', 'execute') or has_table_privilege('authenticated', 'public.game_range', 'select') then raise exception 'FAIL: quyền'; end if;
  raise exception 'ALL_OK';
end $$;
