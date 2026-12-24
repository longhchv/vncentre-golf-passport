-- Kiểm thử thành tích giải ngoài (migration 20261224000039).
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.
do $$
declare
  dad uuid := gen_random_uuid(); other uuid := gen_random_uuid(); admin_u uuid := gen_random_uuid();
  a uuid; b uuid; g uuid; n int; ok boolean := false;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (dad, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-er-dad@example.test', now()),
    (other, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-er-other@example.test', now()),
    (admin_u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-er-admin@example.test', now());
  insert into public.user_roles (user_id, role) values (admin_u, 'admin');
  insert into public.students (full_name) values ('Test ER A') returning id into a;
  insert into public.students (full_name) values ('Test ER B') returning id into b;
  insert into public.guardians (user_id, full_name) values (dad, 'Test ER Dad') returning id into g;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (a, g, 'father', true, true, 'admin', 'active', now());

  -- Admin ghi được
  perform set_config('request.jwt.claims', json_build_object('sub', admin_u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', admin_u::text, true);
  execute 'set local role authenticated';
  insert into public.external_results (student_id, year, event_name, rank) values (a, 2025, 'Giải thử 1', 1), (b, 2024, 'Giải thử 2', null);
  execute 'reset role';

  -- Phụ huynh đọc được qua hàm, không đọc hay ghi thẳng bảng
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.external_results_list(a)) <> 1 then raise exception 'FAIL: phụ huynh không thấy giải'; end if;
  if jsonb_array_length(public.external_results_list(b)) <> 0 then raise exception 'FAIL: phụ huynh thấy giải của bạn khác'; end if;
  select count(*) into n from public.external_results;
  if n <> 0 then raise exception 'FAIL: phụ huynh đọc thẳng bảng'; end if;
  begin
    insert into public.external_results (student_id, year, event_name) values (a, 2025, 'Tự khai');
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'FAIL: phụ huynh tự ghi giải'; end if;
  execute 'reset role';

  -- Người ngoài không thấy
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', other::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.external_results_list(a)) <> 0 then raise exception 'FAIL: người ngoài thấy giải'; end if;
  execute 'reset role';

  -- Gộp hồ sơ B vào A: thấy đủ giải của cả hai
  update public.students set merged_into_student_id = a where id = b;
  perform set_config('request.jwt.claims', json_build_object('sub', dad, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', dad::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.external_results_list(a)) <> 2 then raise exception 'FAIL: mất giải sau khi gộp'; end if;
  execute 'reset role';
  raise exception 'ALL_OK';
end $$;
