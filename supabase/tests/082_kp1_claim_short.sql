-- Kiểm thử spec 37 · KP1, KP2, KP4: kích hoạt rút gọn bằng mã trên phiếu, đồng ý ảnh buổi học, danh sách mã để in.
create or replace function pg_temp.act_as(u uuid) returns void language plpgsql as $f$
begin
  execute 'reset role';
  if u is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', u::text, true);
    execute 'set local role authenticated';
  end if;
end $f$;

do $$
declare
  adm uuid := gen_random_uuid();
  coach uuid := gen_random_uuid();
  other_coach uuid := gen_random_uuid();
  pa uuid := gen_random_uuid();   -- phụ huynh đăng ký bằng email, SĐT chưa xác thực
  pb uuid := gen_random_uuid();
  school uuid; cls uuid; ctype uuid; s_dob uuid; s_nodob uuid; c_dob text; c_nodob text;
  r jsonb; ok boolean; g record; n int;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'kp1-adm@example.test', now()),
    (coach, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'kp1-coach@example.test', now()),
    (other_coach, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'kp1-coach2@example.test', now()),
    (pa, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'kp1-pa@example.test', now()),
    (pb, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'kp1-pb@example.test', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin'), (coach, 'coach'), (other_coach, 'coach');
  update public.profiles set status = 'active' where user_id in (coach, other_coach);
  select id into school from public.schools order by created_at limit 1;
  select id into ctype from public.class_types order by created_at limit 1;

  insert into public.students (full_name, date_of_birth, current_school_id) values ('KP Co Ngay Sinh', '2019-03-14', school)
    returning id, claim_code into s_dob, c_dob;
  insert into public.students (full_name, current_school_id) values ('KP Chua Ngay Sinh', school)
    returning id, claim_code into s_nodob, c_nodob;

  ------------------------------------------------------------------ KP-R3: tra mã báo has_dob
  perform pg_temp.act_as(null);
  execute 'set local role anon';
  r := public.claim_lookup(c_dob);
  if r ->> 'result' <> 'ok' or (r ->> 'has_dob')::boolean is not true then raise exception 'FAIL has_dob (có): %', r; end if;
  r := public.claim_lookup(c_nodob);
  if (r ->> 'has_dob')::boolean is not false then raise exception 'FAIL has_dob (không): %', r; end if;

  ------------------------------------------------------------------ KP-R2/R3: không hỏi họ tên, chặn khi thiếu ngày sinh
  perform pg_temp.act_as(pa);
  r := public.claim_start(c_nodob);
  if r ->> 'blocked' <> 'no_dob' then raise exception 'FAIL: hồ sơ thiếu ngày sinh chưa bị chặn: %', r; end if;
  ok := false;
  begin perform public.claim_complete(c_nodob, '{"identity_answer":"KP Chua Ngay Sinh","relationship":"mother","consents":{"terms":true,"privacy":true}}');
  exception when invalid_parameter_value then ok := sqlerrm = 'no_dob'; end;
  if not ok then raise exception 'FAIL: kích hoạt được bằng họ tên khi thiếu ngày sinh'; end if;
  ok := false;
  begin perform public.claim_verify_identity(c_nodob, 'KP Chua Ngay Sinh');
  exception when invalid_parameter_value then ok := sqlerrm = 'no_dob'; end;
  if not ok then raise exception 'FAIL: claim_verify_identity nhận họ tên'; end if;

  r := public.claim_start(c_dob);
  if r ->> 'identity' <> 'dob' or (r ->> 'trusted')::boolean then raise exception 'FAIL claim_start: %', r; end if;
  r := public.claim_verify_identity(c_dob, '2019-03-15');
  if (r ->> 'ok')::boolean or (r ->> 'attempts_left')::int <> 4 then raise exception 'FAIL ngày sinh sai: %', r; end if;
  r := public.claim_verify_identity(c_dob, '2019-03-14');
  if (r ->> 'ok')::boolean is not true then raise exception 'FAIL ngày sinh đúng: %', r; end if;

  -- SĐT sai định dạng bị từ chối
  ok := false;
  begin perform public.claim_complete(c_dob, '{"identity_answer":"2019-03-14","relationship":"mother","parent_phone":"0912345678","consents":{"terms":true,"privacy":true}}');
  exception when invalid_parameter_value then ok := sqlerrm = 'invalid_phone'; end;
  if not ok then raise exception 'FAIL: nhận SĐT sai định dạng'; end if;

  ------------------------------------------------------------------ KP1 màn 3 + KP2
  r := public.claim_complete(c_dob, jsonb_build_object(
    'identity_answer', '2019-03-14', 'relationship', 'mother', 'parent_name', 'Trần Thu Hà', 'parent_phone', '+84912345678',
    'consents', jsonb_build_object('terms', true, 'privacy', true, 'class_photo', true, 'photo', false)));
  if r ->> 'link_status' <> 'active' or (r ->> 'student_id')::uuid <> s_dob then raise exception 'FAIL claim_complete: %', r; end if;
  select gg.full_name, gg.phone into g from public.guardians gg where gg.user_id = pa and gg.deleted_at is null;
  if g.full_name is distinct from 'Trần Thu Hà' or g.phone is distinct from '+84912345678' then
    raise exception 'FAIL: chưa lưu họ tên / SĐT phụ huynh: % %', g.full_name, g.phone;
  end if;
  r := public.my_consents();
  if (r -> 0 -> 'class_photo' ->> 'granted')::boolean is not true then raise exception 'FAIL: chưa ghi class_photo: %', r; end if;
  if (r -> 0 -> 'photo' ->> 'granted')::boolean is not false then raise exception 'FAIL: luồng mã phải ghi cả đồng ý photo: %', r; end if;
  perform public.set_consent(s_dob, 'class_photo', false);
  r := public.my_consents();
  if (r -> 0 -> 'class_photo' ->> 'granted')::boolean is not false then raise exception 'FAIL: tắt class_photo không được: %', r; end if;

  -- Không ghi đè SĐT / họ tên đã có
  perform pg_temp.act_as(null);
  insert into public.students (full_name, date_of_birth, current_school_id) values ('KP Con Thu Hai', '2017-01-02', school)
    returning claim_code into c_nodob;
  perform pg_temp.act_as(pa);
  perform public.claim_complete(c_nodob, '{"identity_answer":"2017-01-02","relationship":"mother","parent_name":"Ten Khac","parent_phone":"+84999999999","consents":{"terms":true,"privacy":true}}');
  select gg.full_name, gg.phone into g from public.guardians gg where gg.user_id = pa and gg.deleted_at is null;
  if g.full_name <> 'Trần Thu Hà' or g.phone <> '+84912345678' then raise exception 'FAIL: ghi đè thông tin phụ huynh'; end if;

  ------------------------------------------------------------------ R1 vẫn giữ: mã dùng một lần
  perform pg_temp.act_as(pb);
  ok := false;
  begin perform public.claim_start(c_dob); exception when invalid_parameter_value then ok := true; end;
  if not ok then raise exception 'FAIL R1: mã dùng được hai lần'; end if;

  ------------------------------------------------------------------ KP4: danh sách mã để in
  perform pg_temp.act_as(null);
  insert into public.classes (name, program_id) values ('KP Lop Thu', (select id from public.programs order by created_at limit 1)) returning id into cls;
  insert into public.class_staff (class_id, user_id, role) values (cls, coach, 'coach');
  insert into public.enrollments (class_id, student_id) select cls, id from public.students where full_name like 'KP %';
  insert into public.students (full_name, current_school_id) values ('KP Thieu Ngay', school) returning id into s_nodob;
  insert into public.enrollments (class_id, student_id) values (cls, s_nodob);

  perform pg_temp.act_as(coach);
  select count(*) into n from public.class_claim_codes(cls);
  if n <> 4 then raise exception 'FAIL: HLV lớp không lấy được đủ mã (%)', n; end if;
  if (select count(*) from public.class_claim_codes(cls) x where not x.has_dob) <> 2
     or (select count(*) from public.class_claim_codes(cls) x where x.used) <> 2 then
    raise exception 'FAIL: has_dob / used sai';
  end if;
  perform pg_temp.act_as(other_coach);
  ok := false;
  begin perform public.class_claim_codes(cls); exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL: HLV lớp khác lấy được mã'; end if;
  perform pg_temp.act_as(null);
  execute 'set local role anon';
  if has_function_privilege('anon', 'public.class_claim_codes(uuid)', 'execute') then raise exception 'FAIL: khách gọi được class_claim_codes'; end if;

  raise exception 'ALL_OK';
end $$;
