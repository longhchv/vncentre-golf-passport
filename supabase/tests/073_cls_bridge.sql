-- Kiểm thử cổng cấp mã VNC cho web Lãnh sự (migration 20261129100001, spec 33).
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.

do $$
declare
  r jsonb; r2 jsonb; code1 text; st1 uuid;
  u uuid := gen_random_uuid();
  u2 uuid := gen_random_uuid();
  code2 text;
begin
  -- 1. Cấp mới theo email
  r := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-1', 'full_name', 'Test Cls Nguyen Van A',
         'contact', 'test-cls-a@example.test', 'birth_year', 1945));
  if r ->> 'result' <> 'ok' or r ->> 'action' <> 'new_self' then raise exception 'FAIL: cấp mới %', r; end if;
  code1 := r ->> 'student_code'; st1 := (r ->> 'student_id')::uuid;
  if code1 is null or code1 not like 'VNC-%' then raise exception 'FAIL: mã VNC %', code1; end if;
  if (select birth_year from public.students where id = st1) <> 1945 then raise exception 'FAIL: năm sinh'; end if;

  -- 2. Gọi lại cùng hồ sơ → trả mã cũ, không tạo thêm
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-1', 'full_name', 'Test Cls Nguyen Van A', 'contact', 'test-cls-a@example.test'));
  if r2 ->> 'action' <> 'already' or r2 ->> 'student_code' <> code1 then raise exception 'FAIL: gọi lại %', r2; end if;

  -- 3. Hồ sơ khác, cùng liên hệ, cùng tên → dùng lại hồ sơ self
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-2', 'full_name', 'Test Cls  Nguyen Van A', 'contact', 'TEST-cls-a@example.test'));
  if r2 ->> 'action' <> 'reuse' or r2 ->> 'student_code' <> code1 then raise exception 'FAIL: dùng lại theo liên hệ %', r2; end if;

  -- 4. Cùng liên hệ khác tên → chờ chọn
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-3', 'full_name', 'Test Cls Tran Thi B', 'contact', 'test-cls-a@example.test'));
  if r2 ->> 'result' <> 'suspect' or r2 ->> 'reason' <> 'contact_other_name' then raise exception 'FAIL: nghi trùng liên hệ %', r2; end if;

  -- 5. Cùng tên khác liên hệ → chờ chọn; chọn 'new' thì tạo mới
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-4', 'full_name', 'Test Cls Nguyen Van A', 'contact', '0912000111'));
  if r2 ->> 'result' <> 'suspect' or r2 ->> 'reason' <> 'same_name_other_contact' then raise exception 'FAIL: nghi trùng tên %', r2; end if;
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-4', 'full_name', 'Test Cls Nguyen Van A', 'contact', '0912000111', 'decision', 'new'));
  if r2 ->> 'result' <> 'ok' or r2 ->> 'student_code' = code1 then raise exception 'FAIL: chọn tạo mới %', r2; end if;

  -- 6. Liên hệ sai → lỗi
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-5', 'full_name', 'X Y', 'contact', 'abc'));
  if r2 ->> 'error' <> 'contact_invalid' then raise exception 'FAIL: liên hệ sai %', r2; end if;

  -- 7a. Tài khoản có email CHƯA xác nhận trùng hồ sơ lập sẵn → không được nhận, tạo hồ sơ mới
  r2 := public.cls_issue_person(jsonb_build_object('cls_person_id', 'test-cls-6', 'full_name', 'Test Cls Le Van C',
          'contact', 'test-cls-c@example.test'));
  code2 := r2 ->> 'student_code';
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  values (u2, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-cls-c@example.test', null);
  perform set_config('request.jwt.claims', json_build_object('sub', u2, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u2::text, true);
  execute 'set local role authenticated';
  r2 := public.auth_onboard('Test Cls Le Van C', 1950, 'adult');
  execute 'reset role';
  if (r2 ->> 'claimed')::boolean or r2 ->> 'student_code' = code2 then raise exception 'FAIL: email chưa xác nhận vẫn nhận hồ sơ %', r2; end if;

  -- 7. Đăng ký tài khoản bằng email đó → auth_onboard nhận hồ sơ lập sẵn, giữ mã cũ
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-cls-a@example.test', now());
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
  r2 := public.auth_onboard('Test Cls Nguyen Van A', 1945, 'adult');
  execute 'reset role';
  if (r2 ->> 'claimed')::boolean is not true or r2 ->> 'student_code' <> code1 then raise exception 'FAIL: nhận hồ sơ khi đăng nhập %', r2; end if;
  if (select user_id from public.guardians g join public.student_guardians sg on sg.guardian_id = g.id
      where sg.student_id = st1 and sg.relationship = 'self' and sg.deleted_at is null limit 1) <> u then
    raise exception 'FAIL: người giám hộ chưa nối tài khoản';
  end if;

  -- 8. anon / authenticated không gọi được cls_issue_person
  begin
    execute 'set local role authenticated';
    perform public.cls_issue_person('{}'::jsonb);
    execute 'reset role';
    raise exception 'FAIL: authenticated gọi được cls_issue_person';
  exception when insufficient_privilege then execute 'reset role';
  end;

  raise exception 'ALL_OK';
end $$;
