-- Kiểm thử spec 34 "Đăng nhập không cần nhớ mã VNC" (migration 20261201000002), theo tiêu chí mục 4:
--   1. email đã có trong guardians → thấy danh sách con, xác nhận thì con thuộc tài khoản
--   2. email chưa xác thực → không tự nhận con
--   3. đường dẫn /vao: kiểm tra không dùng mất mã; dùng lần 2 hoặc quá hạn → báo đã dùng / hết hạn
--   4. sso với return ngoài danh sách → từ chối
--   5. mã đổi sso_exchange dùng lần 2 hoặc quá 2 phút → lỗi
--   6. tìm lại hồ sơ bằng SĐT: khớp → yêu cầu chờ duyệt, không lộ thông tin con; sai quá số lần → tạm khoá
--   (7. không màn hình đăng nhập nào yêu cầu mã VNC: src/features/auth/noVncLogin.test.ts)
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.

do $$
declare
  u uuid := gen_random_uuid();      -- phụ huynh đã có dòng guardians riêng (đã qua bước Chào mừng), email đã xác thực
  w uuid := gen_random_uuid();      -- phụ huynh chưa có dòng guardians, email đã xác thực
  v uuid := gen_random_uuid();      -- email CHƯA xác thực
  x uuid := gen_random_uuid();      -- thử SĐT sai nhiều lần
  adm uuid := gen_random_uuid();
  nu uuid := gen_random_uuid();     -- tài khoản mới tạo khi dùng đường dẫn /vao
  gu uuid; g1 uuid; g2 uuid; g3 uuid; g4 uuid; g5 uuid;
  k1 uuid; k2 uuid; k3 uuid; k4 uuid; k5 uuid; k6 uuid;
  j jsonb; j2 jsonb; v_code text; v_url text; v_tok text; v_link uuid; n int; i int;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s34-u@example.test', now()),
    (w, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s34-w@example.test', now()),
    (v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s34-v@example.test', null),
    (x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s34-x@example.test', now()),
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s34-adm@example.test', now()),
    (nu, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'g-test@noemail.vncentre.net', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  insert into public.students (full_name, birth_year) values ('Test S34 Kid One', 2015) returning id into k1;
  insert into public.students (full_name, birth_year) values ('Test S34 Kid Two', 2017) returning id into k2;
  insert into public.students (full_name, birth_year) values ('Test S34 Kid Three', 2016) returning id into k3;
  insert into public.students (full_name, birth_year) values ('Test S34 Kid Four', 2014) returning id into k4;
  insert into public.students (full_name, birth_year) values ('Test S34 Kid Five', 2013) returning id into k5;
  insert into public.students (full_name, birth_year) values ('Test S34 Phone Kid', 2015) returning id into k6;
  insert into public.guardians (user_id, full_name) values (u, 'Test S34 U') returning id into gu;
  -- Đơn giải SNAG: email viết hoa, có khoảng trắng
  insert into public.guardians (full_name, email) values ('Test S34 G1', '  TEST-S34-U@Example.test ') returning id into g1;
  insert into public.guardians (full_name, email) values ('Test S34 G2', 'test-s34-w@example.test') returning id into g2;
  insert into public.guardians (full_name, email) values ('Test S34 G3', 'test-s34-v@example.test') returning id into g3;
  insert into public.guardians (full_name, phone) values ('Test S34 G4', '+84900000341') returning id into g4;
  insert into public.guardians (full_name, phone) values ('Test S34 G5', '+84912345678') returning id into g5;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at) values
    (k1, g1, 'guardian', true, true, 'league', 'active', now()),
    (k2, g1, 'guardian', true, true, 'league', 'active', now()),
    (k3, g2, 'guardian', true, true, 'league', 'active', now()),
    (k4, g3, 'guardian', true, true, 'league', 'active', now()),
    (k5, g4, 'guardian', true, true, 'league', 'active', now()),
    (k6, g5, 'guardian', true, true, 'league', 'active', now());
  insert into public.consents (guardian_id, student_id, type, version, granted) values (g1, k1, 'photo', 'v1', true);

  -------------------------------------------------------------------------
  -- 1. Email đã xác thực trùng dòng phụ huynh của đơn giải → màn xác nhận; nhận K1, bỏ K2 ("không phải con tôi")
  -------------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
  j := public.my_guardian_claims();
  if jsonb_array_length(j) <> 2 then raise exception 'FAIL 1: danh sách con %', j; end if;
  if j -> 0 ->> 'name_masked' = 'Test S34 Kid One' or j -> 0 ->> 'source' <> 'league' or (j -> 0 ->> 'birth_year')::int <> 2015 then
    raise exception 'FAIL 1: tên phải viết tắt, có năm sinh và nơi đăng ký %', j -> 0;
  end if;
  j := public.my_guardian_claim(array[k1], array[k2]);
  if (j ->> 'claimed')::int <> 1 or (j ->> 'dismissed')::int <> 1 then raise exception 'FAIL 1: kết quả nhận %', j; end if;
  if not public.is_guardian_of(k1) then raise exception 'FAIL 1: K1 chưa thuộc tài khoản'; end if;
  if public.is_guardian_of(k2) then raise exception 'FAIL 1: K2 bị nhận dù phụ huynh bấm không phải'; end if;
  if jsonb_array_length(public.my_guardian_claims()) <> 0 then raise exception 'FAIL 1: K2 đã bỏ vẫn bị hỏi lại'; end if;
  execute 'reset role';
  if (select guardian_id from public.student_guardians where student_id = k1 and deleted_at is null) <> gu then
    raise exception 'FAIL 1: liên kết K1 chưa chuyển sang dòng của tài khoản';
  end if;
  if not exists (select 1 from public.consents where guardian_id = gu and student_id = k1 and type = 'photo' and granted) then
    raise exception 'FAIL 1: đồng ý ảnh chưa đi theo';
  end if;
  if (select deleted_at from public.guardians where id = g1) is not null then raise exception 'FAIL 1: G1 còn K2 mà bị đánh dấu gộp'; end if;
  if (select count(*) from public.guardian_claim_log where user_id = u) <> 2
     or not exists (select 1 from public.audit_logs where actor_user_id = u and action = 'guardian.claim_by_email') then
    raise exception 'FAIL 1: nhật ký tự nhận';
  end if;

  -- Tài khoản chưa có dòng phụ huynh, nhận đủ con của dòng đó → gắn luôn user_id vào dòng (không tạo dòng mới)
  perform set_config('request.jwt.claims', json_build_object('sub', w, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', w::text, true);
  execute 'set local role authenticated';
  j := public.my_guardian_claim(array[k3]);
  if (j ->> 'claimed')::int <> 1 or public.my_guardian_id() <> g2 or not public.is_guardian_of(k3) then
    raise exception 'FAIL 1: gắn user_id vào dòng có sẵn %', j;
  end if;
  execute 'reset role';

  -------------------------------------------------------------------------
  -- 2. Email chưa xác thực → không thấy con, không nhận được
  -------------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', v, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', v::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.my_guardian_claims()) <> 0 then raise exception 'FAIL 2: email chưa xác thực vẫn thấy con'; end if;
  begin
    perform public.my_guardian_claim(array[k4]);
    raise exception 'FAIL 2: email chưa xác thực vẫn nhận được';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';
  if public.is_guardian_of(k4) or (select user_id from public.guardians where id = g3) is not null then raise exception 'FAIL 2: K4 bị nhận'; end if;

  -------------------------------------------------------------------------
  -- 3. Đường dẫn /vao: tạo (admin), kiểm tra nhiều lần không mất mã, dùng 1 lần, lần 2 báo đã dùng, quá hạn báo hết hạn
  -------------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  j := public.login_link_create(k5);
  execute 'reset role';
  v_url := j ->> 'url';
  v_tok := substring(v_url from '/vao/([A-Za-z0-9_-]+)$');
  if v_tok is null or length(v_tok) < 30 or j ->> 'message_vi' not like '%không cần nhớ mã%' then raise exception 'FAIL 3: đường dẫn %', j; end if;
  if exists (select 1 from public.login_links where token_hash = v_tok) then raise exception 'FAIL 3: mã lưu dạng chữ thường'; end if;
  -- Zalo mở trước / tải trang nhiều lần: chỉ kiểm tra, mã vẫn còn
  for i in 1..3 loop j := public.login_link_check(v_tok); end loop;
  if j ? 'error' or (j ->> 'guardian_id')::uuid <> g4 or j ->> 'user_id' is not null then raise exception 'FAIL 3: kiểm tra mã %', j; end if;
  v_link := (j ->> 'link_id')::uuid;
  -- Bấm "Vào hồ sơ của con": Edge Function tạo tài khoản (email ẩn) rồi đánh dấu đã dùng, gắn tài khoản vào dòng phụ huynh
  j2 := public.login_link_finish(v_link, g4, nu);
  if not coalesce((j2 ->> 'ok')::boolean, false) or (select user_id from public.guardians where id = g4) <> nu then raise exception 'FAIL 3: dùng mã %', j2; end if;
  if (public.login_link_finish(v_link, g4, nu)) ->> 'error' <> 'used' then raise exception 'FAIL 3: dùng lần 2 không bị chặn'; end if;
  if (public.login_link_check(v_tok)) ->> 'error' <> 'used' then raise exception 'FAIL 3: kiểm tra sau khi dùng'; end if;
  -- Quá 7 ngày
  j := public.league_login_link(jsonb_build_object('vnc', (select student_code from public.students where id = k5)));
  v_tok := substring(j ->> 'url' from '/vao/([A-Za-z0-9_-]+)$');
  if v_tok is null or (j ->> 'expires_at')::timestamptz < now() + interval '6 days 23 hours' then raise exception 'FAIL 3: league_login_link %', j; end if;
  update public.login_links set expires_at = now() - interval '1 second' where token_hash = public.token_sha256(v_tok);
  if (public.login_link_check(v_tok)) ->> 'error' <> 'expired' then raise exception 'FAIL 3: quá hạn'; end if;
  if (public.league_login_link('{"vnc": "VNC-000000"}')) ->> 'error' <> 'not_found' then raise exception 'FAIL 3: mã VNC không có'; end if;
  if (public.login_link_check('sai-ma')) ->> 'error' <> 'invalid' then raise exception 'FAIL 3: mã sai'; end if;
  -- Người thường không tạo được đường dẫn
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', u::text, true);
  execute 'set local role authenticated';
  begin
    perform public.login_link_create(k1);
    raise exception 'FAIL 3: phụ huynh tạo được đường dẫn';
  exception when insufficient_privilege then null;
  end;

  -------------------------------------------------------------------------
  -- 4. sso: return ngoài danh sách → từ chối
  -------------------------------------------------------------------------
  if not public.sso_check('league', 'https://league.vncentre.net/dang-ky') then raise exception 'FAIL 4: league hợp lệ bị từ chối'; end if;
  if not public.sso_check('hdcp', 'https://hdcp.vncentre.net') then raise exception 'FAIL 4: hdcp hợp lệ bị từ chối'; end if;
  if public.sso_check('league', 'https://evil.example.com/') or public.sso_check('league', 'http://league.vncentre.net/')
     or public.sso_check('league', 'https://league.vncentre.net.evil.com/') or public.sso_check('league', 'https://league.vncentre.net@evil.com/')
     or public.sso_check('league', 'https://hdcp.vncentre.net/') or public.sso_check('khac', 'https://league.vncentre.net/')
     or public.sso_check('league', 'javascript:alert(1)') or public.sso_check('league', null) then
    raise exception 'FAIL 4: return ngoài danh sách được chấp nhận';
  end if;
  begin
    perform public.sso_issue('league', 'https://evil.example.com/');
    raise exception 'FAIL 4: sso_issue nhận return lạ';
  exception when insufficient_privilege then null;
  end;

  -------------------------------------------------------------------------
  -- 5. Mã đổi: một lần, 2 phút, đúng app
  -------------------------------------------------------------------------
  j := public.sso_issue('league', 'https://league.vncentre.net/dang-ky?b=1#top');
  execute 'reset role';
  v_code := substring(j ->> 'redirect' from '[?&]code=([A-Za-z0-9_-]+)');
  if j ->> 'redirect' not like 'https://league.vncentre.net/dang-ky?b=1&code=%#top' then raise exception 'FAIL 5: địa chỉ quay về %', j; end if;
  if (public.sso_exchange(v_code, 'hdcp')) ->> 'error' <> 'invalid_code' then raise exception 'FAIL 5: mã của app khác'; end if;
  j := public.sso_exchange(v_code);
  if j ? 'error' or j ->> 'email' <> 'test-s34-u@example.test' or jsonb_array_length(j -> 'children') <> 1
     or j -> 'children' -> 0 ->> 'vnc' <> (select student_code from public.students where id = k1)
     or (j -> 'children' -> 0 ->> 'birth_year')::int <> 2015 then
    raise exception 'FAIL 5: phản hồi sso_exchange %', j;
  end if;
  raise notice 'VI_DU sso_exchange: %', j;
  if (public.sso_exchange(v_code)) ->> 'error' <> 'code_used' then raise exception 'FAIL 5: dùng mã lần 2'; end if;
  execute 'set local role authenticated';
  v_code := substring((public.sso_issue('league', 'https://league.vncentre.net/')) ->> 'redirect' from '[?&]code=([A-Za-z0-9_-]+)');
  execute 'reset role';
  update public.sso_codes set expires_at = now() - interval '1 second' where code_hash = public.token_sha256(v_code);
  if (public.sso_exchange(v_code)) ->> 'error' <> 'code_expired' then raise exception 'FAIL 5: mã quá 2 phút'; end if;
  if (select count(*) from public.sso_codes where code_hash = v_code) > 0 then raise exception 'FAIL 5: mã lưu dạng chữ thường'; end if;

  -------------------------------------------------------------------------
  -- 6. Tìm lại hồ sơ của con bằng tên + năm sinh + SĐT
  -------------------------------------------------------------------------
  perform set_config('request.jwt.claims', json_build_object('sub', w, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', w::text, true);
  execute 'set local role authenticated';
  j := public.find_child_by_phone(jsonb_build_object('child_name', 'test s34  phone kid', 'birth_year', 2015, 'phone', '0912 345 678',
         'relationship', 'mother', 'consents', jsonb_build_object('terms', true, 'privacy', true)));
  if j <> '{"result": "pending"}'::jsonb then raise exception 'FAIL 6: khớp phải chỉ trả "pending" %', j; end if;
  if public.is_guardian_of(k6, true) then raise exception 'FAIL 6: nối ngay khi chưa duyệt'; end if;
  execute 'reset role';
  if not exists (select 1 from public.link_requests where requester_user_id = w and student_id = k6 and status = 'pending' and method = 'manual_review') then
    raise exception 'FAIL 6: chưa tạo yêu cầu chờ duyệt';
  end if;
  if not exists (select 1 from public.notifications where user_id = w and type = 'link_request_pending') then raise exception 'FAIL 6: thông báo chờ'; end if;
  -- Admin duyệt theo luồng step 11 → con hiện ở trang phụ huynh
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  perform public.approve_link_request((select id from public.link_requests where requester_user_id = w and student_id = k6), k6);
  execute 'reset role';
  -- Sai quá số lần → tạm khoá
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', x::text, true);
  execute 'set local role authenticated';
  for i in 1..5 loop
    j := public.find_child_by_phone(jsonb_build_object('child_name', 'Test S34 Phone Kid', 'birth_year', 2015, 'phone', '09000000' || lpad(i::text, 2, '0'),
           'relationship', 'father', 'consents', jsonb_build_object('terms', true, 'privacy', true)));
    if j ->> 'result' <> 'not_found' or j ? 'student_id' then raise exception 'FAIL 6: lần sai % %', i, j; end if;
  end loop;
  j := public.find_child_by_phone(jsonb_build_object('child_name', 'Test S34 Phone Kid', 'birth_year', 2015, 'phone', '0912345678',
         'relationship', 'father', 'consents', jsonb_build_object('terms', true, 'privacy', true)));
  if j ->> 'result' <> 'locked' then raise exception 'FAIL 6: sai quá số lần chưa bị khoá %', j; end if;
  execute 'reset role';
  if exists (select 1 from public.link_requests where requester_user_id = x) then raise exception 'FAIL 6: bị khoá vẫn tạo yêu cầu'; end if;

  -- Quyền: anon / authenticated không gọi được hàm của máy chủ
  execute 'set local role authenticated';
  begin
    perform public.sso_exchange('x');
    raise exception 'FAIL: authenticated gọi được sso_exchange';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.login_link_finish(v_link, g4, x);
    raise exception 'FAIL: authenticated gọi được login_link_finish';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';

  raise exception 'ALL_OK';
end $$;
