-- Kiểm thử đường ra sân (migration 20261224000049).
create or replace function pg_temp.act_as(u uuid) returns void language plpgsql as $f$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
end $f$;
do $$
declare dad uuid := gen_random_uuid(); kid uuid := gen_random_uuid(); other uuid := gen_random_uuid(); a uuid; g uuid; gk uuid; ok int := 0;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  select x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-pe-' || x || '@example.test', now() from unnest(array[dad, kid, other]) x;
  insert into public.students (full_name, date_of_birth) values ('Test Peers', (public.vn_today() - interval '10 years')::date) returning id into a;
  insert into public.guardians (user_id, full_name) values (dad, 'Test Peers Dad') returning id into g;
  insert into public.guardians (user_id, full_name) values (kid, 'Test Peers Kid') returning id into gk;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', false, true, 'admin', 'active', now()), (a, gk, 'self', true, true, 'admin', 'active', now());
  perform pg_temp.act_as(dad);
  if public.course_step_get(a) <> 0 then raise exception 'FAIL: mặc định'; end if;
  perform public.course_step_set(a, 2);
  perform public.course_step_set(a, 3);
  if public.course_step_get(a) <> 3 then raise exception 'FAIL: đọc lại'; end if;
  begin perform public.course_step_set(a, 8); exception when check_violation then ok := ok + 1; end;
  begin perform 1 from public.course_steps; exception when insufficient_privilege then ok := ok + 1; end;
  perform pg_temp.act_as(kid);
  if public.course_step_get(a) <> 3 then raise exception 'FAIL: con đọc'; end if;
  perform pg_temp.act_as(other);
  begin perform public.course_step_get(a); exception when insufficient_privilege then ok := ok + 1; end;
  begin perform public.course_step_set(a, 1); exception when insufficient_privilege then ok := ok + 1; end;
  execute 'reset role';
  if ok <> 4 then raise exception 'FAIL: chặn %', ok; end if;
  raise exception 'ALL_OK';
end $$;
