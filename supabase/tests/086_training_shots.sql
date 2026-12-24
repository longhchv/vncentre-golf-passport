-- Kiểm thử lưu từng quả (migration 20261224000046).
do $$
declare dad uuid := gen_random_uuid(); other uuid := gen_random_uuid(); a uuid; g uuid; c uuid; r jsonb; ok int := 0; bad jsonb;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (dad, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-sh-dad@example.test', now()),
    (other, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-sh-other@example.test', now());
  update public.app_settings set value = '"all"' where key = 'training.visibility';
  insert into public.students (full_name) values ('Test Shots') returning id into a;
  insert into public.guardians (user_id, full_name) values (dad, 'Test Shots Dad') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', true, true, 'admin', 'active', now());
  select id into c from public.training_challenges where code = 'L17-TEE';
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  r := public.training_submit_shots(a, c, array[4], '[[true,false,true,true,true]]', null, true);
  if r ->> 'status' <> 'approved' then raise exception 'FAIL: trạng thái %', r; end if;
  if not exists (select 1 from public.training_challenge_results where id = (r ->> 'id')::uuid and made = array[4] and shots = '[[true,false,true,true,true]]') then raise exception 'FAIL: chưa lưu từng quả'; end if;
  foreach bad in array array['[[true,true,true,true,true]]', '[[true,true,true,true]]', '[[1,1,1,1,0]]', '[]', '{}', '["x"]']::jsonb[] loop
    begin perform public.training_submit_shots(a, c, array[4], bad); exception when sqlstate '22023' then ok := ok + 1; end;
  end loop;
  r := public.training_submit_shots(a, c, array[2], '[null]');
  if r ->> 'status' <> 'below' then raise exception 'FAIL: chỉ nhập tổng'; end if;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', other::text, true);
  execute 'set local role authenticated';
  begin perform public.training_submit_shots(a, c, array[4], '[[true,false,true,true,true]]'); exception when insufficient_privilege then ok := ok + 1; end;
  execute 'reset role';
  if ok <> 7 then raise exception 'FAIL: chặn %', ok; end if;
  raise exception 'ALL_OK';
end $$;
