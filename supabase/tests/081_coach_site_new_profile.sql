-- Kiểm thử migration 20261208000007: HLV mới tự tạo hồ sơ, tải ảnh bằng; VN Centre duyệt
--   1. Gửi đơn: thiếu đồng ý / thiếu số điện thoại → lỗi; đường dẫn ảnh phải trong thư mục của mình
--   2. Một tài khoản chỉ một đơn đang mở; trùng địa chỉ hồ sơ → slug_taken
--   3. Thêm bằng cho đơn của mình; người khác không thêm được
--   4. Chưa duyệt: trang công khai không có hồ sơ; duyệt → có hồ sơ, tài khoản thành chủ hồ sơ, gửi cập nhật được
--   5. Bằng đã xác minh hiện công khai, không lộ số điện thoại, email, đường dẫn ảnh bằng
--   6. Người thường không gọi được hàm admin; anon không gửi đơn được
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); adm uuid := gen_random_uuid();
  app uuid; cert uuid; j jsonb; ok boolean;
  as_user constant text := 'set local role authenticated';
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35n-a@example.test', now()),
    (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35n-b@example.test', now()),
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35n-adm@example.test', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  -- 1
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute as_user;
  ok := false; begin perform public.coach_site_apply('hlv-moi-test', 'HLV Mới', 'Hà Nội', '{"intro":"Xin chào"}', '{"phone":"0901234567"}', null);
  exception when others then ok := sqlerrm = 'missing_consent'; end;
  if not ok then raise exception 'FAIL 1a'; end if;
  ok := false; begin perform public.coach_site_apply('hlv-moi-test', 'HLV Mới', 'Hà Nội', '{}', '{"consent":true}', null);
  exception when others then ok := sqlerrm = 'missing_phone'; end;
  if not ok then raise exception 'FAIL 1b'; end if;
  ok := false; begin perform public.coach_site_apply('hlv-moi-test', 'HLV Mới', 'Hà Nội', '{}', '{"consent":true,"phone":"0901234567"}', b::text || '/x.jpg');
  exception when others then ok := sqlerrm like 'invalid_value%'; end;
  if not ok then raise exception 'FAIL 1c: ảnh của người khác'; end if;
  app := (public.coach_site_apply('hlv-moi-test', 'HLV Mới', 'Hà Nội', '{"intro":"Xin chào","fee":"500k"}',
          '{"consent":true,"phone":"0901234567","note":"CGI khoá 3"}', a::text || '/avatar.jpg') ->> 'id')::uuid;
  -- 2
  ok := false; begin perform public.coach_site_apply('hlv-moi-test-2', 'HLV Mới', null, '{}', '{"consent":true,"phone":"0901234567"}', null);
  exception when others then ok := sqlerrm = 'already_applied'; end;
  if not ok then raise exception 'FAIL 2a'; end if;
  -- 3
  ok := false; begin perform public.coach_site_cert_add('SNAG Golf Coach Level 1', 'SNAG Golf', '2025', 'khac/x.jpg', app, null);
  exception when others then ok := sqlerrm like 'invalid_value%'; end;
  if not ok then raise exception 'FAIL 3a: đường dẫn sai'; end if;
  cert := (public.coach_site_cert_add('SNAG Golf Coach Level 1', 'SNAG Golf', '2025', a::text || '/snag.jpg', app, null) ->> 'id')::uuid;
  j := public.coach_site_me();
  if jsonb_array_length(j -> 'applications') <> 1 or jsonb_array_length(j -> 'certs') <> 1 then raise exception 'FAIL 3b: %', j; end if;
  execute 'reset role';

  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', b::text, true);
  execute as_user;
  ok := false; begin perform public.coach_site_cert_add('Bằng giả', null, null, b::text || '/f.jpg', app, null);
  exception when others then ok := sqlerrm = 'not_profile_owner'; end;
  if not ok then raise exception 'FAIL 3c: người khác thêm bằng'; end if;
  ok := false; begin perform public.coach_site_apply('hlv-moi-test', 'Trùng', null, '{}', '{"consent":true,"phone":"0901234567"}', null);
  exception when others then ok := sqlerrm = 'slug_taken'; end;
  if not ok then raise exception 'FAIL 2b'; end if;
  ok := false; begin perform public.coach_site_admin_apps('pending');
  exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL 6a'; end if;
  execute 'reset role';

  -- 4
  if jsonb_array_length(public.coach_site_public() -> 'new_profiles') <> 0 then raise exception 'FAIL 4a: hiện khi chưa duyệt'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute as_user;
  j := public.coach_site_admin_apps('pending');
  if jsonb_array_length(j -> 'apps') <> 1 or (j -> 'apps' -> 0 -> 'private' ->> 'phone') <> '0901234567'
     or jsonb_array_length(j -> 'certs') <> 1 then raise exception 'FAIL 4b: %', j; end if;
  ok := false; begin perform public.coach_site_review_app(app, true, 'abc');
  exception when others then ok := sqlerrm like 'invalid_value%'; end;
  if not ok then raise exception 'FAIL 4c: nhóm sai'; end if;
  perform public.coach_site_review_app(app, true, 'cgi', null, 'OK');
  -- 5
  perform public.coach_site_review_cert(cert, true, 'Đã xem bản gốc');
  execute 'reset role';
  j := public.coach_site_public();
  if jsonb_array_length(j -> 'new_profiles') <> 1 or (j -> 'new_profiles' -> 0 ->> 'grp') <> 'cgi'
     or (j -> 'new_profiles' -> 0 -> 'data' ->> 'fee') <> '500k' then raise exception 'FAIL 4d: %', j -> 'new_profiles'; end if;
  if (j -> 'certs' -> 0 ->> 'coach_slug') <> 'hlv-moi-test' then raise exception 'FAIL 5a: %', j -> 'certs'; end if;
  if j::text like '%0901234567%' or j::text like '%snag.jpg%' or j::text like '%example.test%' then raise exception 'FAIL 5b: lộ thông tin riêng'; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute as_user;
  perform public.coach_site_submit('profile', 'hlv-moi-test', '{"fee":"600k"}');
  perform public.coach_site_cert_add('R&A CGI', 'The R&A', '2024', a::text || '/cgi.jpg', null, 'hlv-moi-test');
  execute 'reset role';

  -- 6
  execute 'set local role anon';
  ok := false; begin perform public.coach_site_apply('x-y', 'Ẩn danh', null, '{}', '{"consent":true,"phone":"0901234567"}', null);
  exception when insufficient_privilege then ok := true; end;
  execute 'reset role';
  if not ok then raise exception 'FAIL 6b: anon gửi đơn'; end if;
  raise exception 'ALL_OK';
end $$;
