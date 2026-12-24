-- Kiểm thử thứ hạng ở màn hình đầu (migration 20261224000043).
do $$
declare dad uuid := gen_random_uuid(); other uuid := gen_random_uuid(); a uuid; g uuid; v jsonb; ok boolean := false;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (dad, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-rk-dad@example.test', now()),
    (other, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-rk-other@example.test', now());
  insert into public.students (full_name) values ('Test RK') returning id into a;
  insert into public.guardians (user_id, full_name) values (dad, 'Test RK Dad') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', true, true, 'admin', 'active', now());
  insert into public.external_rankings (student_id, source, rank) values (a, 'wagr', 900), (a, 'vga', 5);
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  v := public.student_rankings(a);
  if jsonb_array_length(v) <> 2 then raise exception 'FAIL: phụ huynh phải thấy 2 hạng, có %', v; end if;
  begin insert into public.external_rankings (student_id, source, rank) values (a, 'vga', 1);
  exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL: phụ huynh tự ghi hạng'; end if;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', other::text, true);
  execute 'set local role authenticated';
  if public.student_rankings(a) <> '[]'::jsonb then raise exception 'FAIL: người ngoài thấy hạng'; end if;
  execute 'reset role';
  raise exception 'ALL_OK';
end $$;
