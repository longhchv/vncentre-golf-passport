-- Kiểm thử spec 35 "coach.vncentre.net dùng chung đăng nhập Golf Passport" (migration 20261207000001):
--   1. sso: app coach quay về coach.vncentre.net được, tên miền khác bị từ chối; mã của coach chỉ dùng được cho coach
--   2. HLV xin nhận hồ sơ → chờ duyệt; chưa được duyệt thì không gửi cập nhật hồ sơ được
--   3. Admin duyệt → HLV gửi cập nhật hồ sơ; trường lạ / đường dẫn không https / quá dài bị từ chối
--   4. Người khác không xin được hồ sơ đã có chủ; không đọc được bài của nhau; không ghi thẳng vào bảng; không gọi được hàm admin
--   5. Admin duyệt bài (có biên tập) → coach_site_public() (anon) thấy, không có user_id/email; bài bị từ chối thì không thấy
--   6. Rút bài đang chờ; giới hạn số bài chờ; thu hồi chủ hồ sơ thì cập nhật cũ không còn hiện
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.

do $$
declare
  a uuid := gen_random_uuid();      -- HLV A
  b uuid := gen_random_uuid();      -- HLV B
  adm uuid := gen_random_uuid();
  c1 uuid; c2 uuid; p1 uuid; p2 uuid; t1 uuid; t2 uuid; t3 uuid;
  j jsonb; v_code text; n int; i int; ok boolean;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35-a@example.test', now()),
    (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35-b@example.test', now()),
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35-adm@example.test', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  ---------------------------------------------------------------- 1. sso
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  ok := false;
  begin
    perform public.sso_issue('coach', 'https://evil.example.com/');
  exception when others then ok := true;
  end;
  if not ok then raise exception 'FAIL 1a: sso nhận return lạ'; end if;
  j := public.sso_issue('coach', 'https://coach.vncentre.net/#ho-so-cua-toi');
  if (j ->> 'redirect') !~ '^https://coach\.vncentre\.net/\?code=[A-Za-z0-9_-]+#ho-so-cua-toi$' then
    raise exception 'FAIL 1b: redirect sai %', j;
  end if;
  v_code := substring(j ->> 'redirect' from 'code=([A-Za-z0-9_-]+)');
  execute 'reset role';
  if public.sso_consume_user(v_code, 'hdcp') ->> 'error' <> 'invalid_code' then raise exception 'FAIL 1c: mã coach dùng được cho hdcp'; end if;
  if (public.sso_consume_user(v_code, 'coach') ->> 'user_id')::uuid is distinct from a then raise exception 'FAIL 1d: mã coach không đổi được'; end if;

  ---------------------------------------------------------------- 2. xin nhận hồ sơ
  execute 'set local role authenticated';
  j := public.coach_site_claim('Phuong-Cong-Dat', 'Em là Đạt, số Zalo đã đăng ký với VN Centre');
  c1 := (j ->> 'id')::uuid;
  if j ->> 'status' <> 'pending' then raise exception 'FAIL 2a: %', j; end if;
  if (public.coach_site_claim('phuong-cong-dat') ->> 'already')::boolean is not true then raise exception 'FAIL 2b: xin trùng'; end if;
  ok := false;
  begin perform public.coach_site_submit('profile', 'phuong-cong-dat', '{"fee":"500.000đ/buổi"}');
  exception when others then ok := sqlerrm = 'not_profile_owner'; end;
  if not ok then raise exception 'FAIL 2c: chưa duyệt mà gửi được cập nhật'; end if;
  ok := false;
  begin perform public.coach_site_claim('bad slug!');
  exception when others then ok := sqlerrm = 'invalid_slug'; end;
  if not ok then raise exception 'FAIL 2d: slug sai vẫn nhận'; end if;
  -- không gọi được hàm admin, không ghi thẳng
  ok := false;
  begin perform public.coach_site_review_claim(c1, true);
  exception when others then ok := sqlerrm = 'forbidden'; end;
  if not ok then raise exception 'FAIL 2e: HLV tự duyệt được'; end if;
  ok := false;
  begin update public.coach_site_claims set status = 'approved' where id = c1;
  exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL 2f: ghi thẳng vào bảng được'; end if;
  execute 'reset role';

  ---------------------------------------------------------------- 3. admin duyệt, HLV gửi cập nhật
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  if jsonb_array_length(public.coach_site_admin_queue() -> 'claims') < 1 then raise exception 'FAIL 3a: admin không thấy yêu cầu'; end if;
  if public.coach_site_review_claim(c1, true, 'Đã gọi xác minh') ->> 'status' <> 'approved' then raise exception 'FAIL 3b'; end if;
  execute 'reset role';

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  p1 := (public.coach_site_submit('profile', 'phuong-cong-dat',
          '{"fee":" 600.000đ/buổi ","schedule":"Tối 2-4-6","online":true,"zalo":"0912 345 678","place":""}') ->> 'id')::uuid;
  if (select payload from public.coach_site_posts where id = p1) <> '{"fee":"600.000đ/buổi","schedule":"Tối 2-4-6","online":true,"zalo":"0912 345 678"}'::jsonb then
    raise exception 'FAIL 3c: làm sạch sai %', (select payload from public.coach_site_posts where id = p1);
  end if;
  foreach v_code in array array['{"password":"x"}', '{"website":"http://a.b"}', '{"fee":1}', '{}',
                                '{"intro":"' || repeat('a', 2001) || '"}'] loop
    ok := false;
    begin perform public.coach_site_submit('profile', 'phuong-cong-dat', v_code::jsonb);
    exception when others then ok := sqlerrm ~ '^(invalid_field|invalid_url|invalid_value|empty_payload|too_long)'; end;
    if not ok then raise exception 'FAIL 3d: nhận nội dung sai %', left(v_code, 40); end if;
  end loop;
  t1 := (public.coach_site_submit('tip', 'phuong-cong-dat', '{"title":"Giữ đầu yên khi putt","group":"putt","body":"Nhìn vào điểm sau bóng."}') ->> 'id')::uuid;
  t2 := (public.coach_site_submit('lesson', null, '{"title":"Bài nháp","body":"..."}') ->> 'id')::uuid;
  ok := false;
  begin perform public.coach_site_submit('tip', null, '{"title":"Thiếu nội dung"}');
  exception when others then ok := sqlerrm = 'missing_title_or_body'; end;
  if not ok then raise exception 'FAIL 3e: mẹo thiếu nội dung vẫn nhận'; end if;
  if jsonb_array_length(public.coach_site_me() -> 'posts') <> 3 then raise exception 'FAIL 3f: coach_site_me sai'; end if;
  -- 6a. rút bài
  if public.coach_site_withdraw(t2) ->> 'status' <> 'withdrawn' then raise exception 'FAIL 6a'; end if;
  execute 'reset role';

  ---------------------------------------------------------------- 4. HLV B
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', b::text, true);
  execute 'set local role authenticated';
  ok := false;
  begin perform public.coach_site_claim('phuong-cong-dat');
  exception when others then ok := sqlerrm = 'already_claimed'; end;
  if not ok then raise exception 'FAIL 4a: xin được hồ sơ đã có chủ'; end if;
  select count(*) into n from public.coach_site_posts;
  if n <> 0 then raise exception 'FAIL 4b: B đọc được bài của A'; end if;
  ok := false;
  begin perform public.coach_site_submit('tip', 'phuong-cong-dat', '{"title":"x","body":"y"}');
  exception when others then ok := sqlerrm = 'not_profile_owner'; end;
  if not ok then raise exception 'FAIL 4c: B gửi dưới tên hồ sơ của A'; end if;
  -- 6b. giới hạn bài chờ
  for i in 1..20 loop perform public.coach_site_submit('tip', null, '{"title":"t","body":"b"}'); end loop;
  ok := false;
  begin perform public.coach_site_submit('tip', null, '{"title":"t","body":"b"}');
  exception when others then ok := sqlerrm = 'too_many_pending'; end;
  if not ok then raise exception 'FAIL 6b: không giới hạn bài chờ'; end if;
  execute 'reset role';

  ---------------------------------------------------------------- 5. duyệt bài, trang công khai
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  perform public.coach_site_review_post(p1, true);
  perform public.coach_site_review_post(t1, true, '{"title":"Giữ đầu yên khi putt","group":"putt","body":"Mắt nhìn điểm sau bóng đến khi nghe tiếng bóng vào lỗ."}', 'Đã biên tập');
  select (j2 ->> 'id')::uuid into t3 from jsonb_array_elements(public.coach_site_admin_queue() -> 'posts') j2
   where j2 -> 'payload' ->> 'title' = 't' limit 1;
  perform public.coach_site_review_post(t3, false, null, 'Nội dung quá ngắn');
  execute 'reset role';

  execute 'set local role anon';
  j := public.coach_site_public();
  execute 'reset role';
  if j -> 'profiles' -> 'phuong-cong-dat' -> 'data' ->> 'fee' <> '600.000đ/buổi' then raise exception 'FAIL 5a: %', j; end if;
  if jsonb_array_length(j -> 'posts') <> 1 or j -> 'posts' -> 0 -> 'data' ->> 'body' not like 'Mắt nhìn%' then raise exception 'FAIL 5b: %', j -> 'posts'; end if;
  if j::text ~ 'test-s35|user_id' then raise exception 'FAIL 5c: lộ thông tin tài khoản'; end if;

  -- cập nhật sau ghi đè trường trùng, giữ trường cũ
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  p2 := (public.coach_site_submit('profile', 'phuong-cong-dat', '{"fee":"700.000đ/buổi"}') ->> 'id')::uuid;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  perform pg_sleep(0.01);
  perform public.coach_site_review_post(p2, true);
  execute 'reset role';
  j := public.coach_site_public() -> 'profiles' -> 'phuong-cong-dat' -> 'data';
  if j ->> 'fee' <> '700.000đ/buổi' or j ->> 'schedule' <> 'Tối 2-4-6' then raise exception 'FAIL 5d: gộp sai %', j; end if;

  ---------------------------------------------------------------- 6c. thu hồi chủ hồ sơ
  execute 'set local role authenticated';
  if public.coach_site_review_claim(c1, false, 'Thu hồi') ->> 'status' <> 'revoked' then raise exception 'FAIL 6c'; end if;
  execute 'reset role';
  if public.coach_site_public() -> 'profiles' ? 'phuong-cong-dat' then raise exception 'FAIL 6d: thu hồi mà cập nhật vẫn hiện'; end if;
  -- B giờ xin được
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', b::text, true);
  execute 'set local role authenticated';
  c2 := (public.coach_site_claim('phuong-cong-dat') ->> 'id')::uuid;
  execute 'reset role';
  if c2 is null then raise exception 'FAIL 6e'; end if;

  raise exception 'ALL_OK';
end $$;
