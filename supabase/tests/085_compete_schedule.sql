-- Kiểm thử lịch thi đấu và mục tiêu (migration 20261224000044).
do $$
declare dad uuid := gen_random_uuid(); other uuid := gen_random_uuid(); a uuid; g uuid; i uuid; ok int := 0;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (dad, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-cs-dad@example.test', now()),
    (other, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-cs-other@example.test', now());
  insert into public.students (full_name) values ('Test CS') returning id into a;
  insert into public.guardians (user_id, full_name) values (dad, 'Test CS Dad') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', true, true, 'admin', 'active', now());
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  i := public.compete_schedule_set(a, 'Giải thử', public.vn_today() + 10, 'Sân A');
  if public.compete_schedule_set(a, 'Giải thử', public.vn_today() + 10, null, 85, 10, 'Bình tĩnh') <> i then raise exception 'FAIL: tạo trùng'; end if;
  if not exists (select 1 from public.compete_schedule where id = i and place = 'Sân A' and goal_score = 85) then raise exception 'FAIL: mục tiêu'; end if;
  begin perform public.compete_schedule_set(a, 'Giải cũ', public.vn_today() - 1); exception when sqlstate '22023' then ok := ok + 1; end;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', other::text, true);
  execute 'set local role authenticated';
  if exists (select 1 from public.compete_schedule) then raise exception 'FAIL: người ngoài đọc được'; end if;
  begin perform public.compete_schedule_set(a, 'X giải', public.vn_today() + 1); exception when insufficient_privilege then ok := ok + 1; end;
  begin perform public.compete_schedule_remove(i); exception when insufficient_privilege then ok := ok + 1; end;
  execute 'reset role';
  if ok <> 3 then raise exception 'FAIL: chặn quyền %', ok; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  perform public.compete_schedule_remove(i);
  if exists (select 1 from public.compete_schedule) then raise exception 'FAIL: chưa bỏ'; end if;
  execute 'reset role';
  raise exception 'ALL_OK';
end $$;
