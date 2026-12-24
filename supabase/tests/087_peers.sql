-- Kiểm thử so với bạn cùng tuổi (migration 20261224000048, 050).
create or replace function pg_temp.act_as(u uuid) returns void language plpgsql as $f$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
end $f$;
do $$
declare dad uuid := gen_random_uuid(); kid uuid := gen_random_uuid(); other uuid := gen_random_uuid(); a uuid; g uuid; gk uuid; r jsonb; ok int := 0;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  select x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-pe-' || x || '@example.test', now() from unnest(array[dad, kid, other]) x;
  insert into public.students (full_name, date_of_birth) values ('Test Peers', (public.vn_today() - interval '10 years')::date) returning id into a;
  insert into public.guardians (user_id, full_name) values (dad, 'Test Peers Dad') returning id into g;
  insert into public.guardians (user_id, full_name) values (kid, 'Test Peers Kid') returning id into gk;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', false, true, 'admin', 'active', now()), (a, gk, 'self', true, true, 'admin', 'active', now());
  perform pg_temp.act_as(dad);
  perform public.peers_set(a, 140, 32, '{"dr": 150, "7i": 95}');
  perform public.peers_set(a, 141);
  r := public.peers_get(a);
  if (r ->> 'height_cm')::numeric <> 141 or (r ->> 'weight_kg')::numeric <> 32 or (r #>> '{clubs,dr}')::int <> 150 or not (r ->> 'see_weight')::boolean then raise exception 'FAIL: bố đọc %', r; end if;
  begin perform public.peers_set(a, null, null, '{"dr": "x"}'); exception when sqlstate '22023' then ok := ok + 1; end;
  begin perform public.peers_set(a, null, null, '{"zz": 100}'); exception when check_violation then ok := ok + 1; end;
  begin perform 1 from public.body_measurements; exception when insufficient_privilege then ok := ok + 1; end;
  if (r ->> 'self_view')::boolean then raise exception 'FAIL: bố không phải self'; end if;
  -- Tài khoản của chính bạn: từ migration 050 cũng thấy và ghi được cân nặng
  perform pg_temp.act_as(kid);
  r := public.peers_get(a);
  if (r ->> 'weight_kg')::numeric <> 32 or not (r ->> 'see_weight')::boolean or not (r ->> 'self_view')::boolean or (r ->> 'height_cm')::numeric <> 141 then raise exception 'FAIL: con đọc %', r; end if;
  perform public.peers_set(a, 142, 33, '{"pw": 70}');
  if (public.peers_get(a) ->> 'weight_kg')::numeric <> 33 then raise exception 'FAIL: con ghi cân nặng'; end if;
  perform pg_temp.act_as(other);
  begin perform public.peers_get(a); exception when insufficient_privilege then ok := ok + 1; end;
  begin perform public.peers_set(a, 150); exception when insufficient_privilege then ok := ok + 1; end;
  execute 'reset role';
  if ok <> 5 then raise exception 'FAIL: chặn %', ok; end if;
  raise exception 'ALL_OK';
end $$;
