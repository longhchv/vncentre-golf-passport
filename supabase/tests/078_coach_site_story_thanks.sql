-- Kiểm thử spec 35 bổ sung (migration 20261207000002): câu chuyện học viên và lời cảm ơn
--   1. story: chỉ chủ hồ sơ gửi được, bắt buộc consent = true
--   2. thanks: tài khoản khác gửi được cho HLV (kể cả hồ sơ chưa có chủ), không tự cảm ơn mình, bắt buộc có lời nhắn
--   3. duyệt xong: coach_site_public thấy cả hai; thanks của hồ sơ chưa có chủ vẫn hiện
-- Quy ước: chạy trong một khối DO; thành công thì raise 'ALL_OK' để toàn bộ dữ liệu thử bị huỷ.
do $$
declare
  a uuid := gen_random_uuid(); p uuid := gen_random_uuid(); adm uuid := gen_random_uuid();
  c1 uuid; s1 uuid; t1 uuid; t2 uuid; j jsonb; ok boolean;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35b-a@example.test', now()),
    (p, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35b-p@example.test', now()),
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35b-adm@example.test', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  perform set_config('request.jwt.claim.sub', a::text, true); execute 'set local role authenticated';
  c1 := (public.coach_site_claim('hlv-a') ->> 'id')::uuid;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', adm::text, true); execute 'set local role authenticated';
  perform public.coach_site_review_claim(c1, true);
  execute 'reset role';

  ---------------------------------------------------------------- 1. story
  perform set_config('request.jwt.claim.sub', a::text, true); execute 'set local role authenticated';
  ok := false;
  begin perform public.coach_site_submit('story', 'hlv-a', '{"title":"Từ chưa cầm gậy đến đi giải","body":"..."}');
  exception when others then ok := sqlerrm = 'missing_consent'; end;
  if not ok then raise exception 'FAIL 1a: thiếu đồng ý vẫn nhận'; end if;
  s1 := (public.coach_site_submit('story', 'hlv-a', '{"title":"Từ chưa cầm gậy đến đi giải","student":"Bạn nhỏ 9 tuổi","before":"Chưa cầm gậy","after":"Đi giải U11","body":"Sau 1 năm","consent":true}') ->> 'id')::uuid;
  ok := false;
  begin perform public.coach_site_submit('thanks', 'hlv-a', '{"message":"Tự khen"}');
  exception when others then ok := sqlerrm = 'own_profile'; end;
  if not ok then raise exception 'FAIL 2a: tự cảm ơn mình được'; end if;
  execute 'reset role';

  ---------------------------------------------------------------- 2. thanks
  perform set_config('request.jwt.claim.sub', p::text, true); execute 'set local role authenticated';
  ok := false;
  begin perform public.coach_site_submit('story', 'hlv-a', '{"title":"x","body":"y","consent":true}');
  exception when others then ok := sqlerrm = 'not_profile_owner'; end;
  if not ok then raise exception 'FAIL 1b: không phải chủ mà gửi câu chuyện được'; end if;
  ok := false;
  begin perform public.coach_site_submit('thanks', 'hlv-a', '{"from_label":"Phụ huynh"}');
  exception when others then ok := sqlerrm = 'missing_message'; end;
  if not ok then raise exception 'FAIL 2b: thiếu lời nhắn vẫn nhận'; end if;
  t1 := (public.coach_site_submit('thanks', 'hlv-a', '{"message":"Cảm ơn thầy đã kiên nhẫn với con","from_label":"Phụ huynh bạn An","relation":"Phụ huynh"}') ->> 'id')::uuid;
  t2 := (public.coach_site_submit('thanks', 'hlv-chua-co-chu', '{"message":"Cảm ơn cô"}') ->> 'id')::uuid;
  execute 'reset role';

  ---------------------------------------------------------------- 3. duyệt, công khai
  perform set_config('request.jwt.claim.sub', adm::text, true); execute 'set local role authenticated';
  perform public.coach_site_review_post(s1, true); perform public.coach_site_review_post(t1, true); perform public.coach_site_review_post(t2, true);
  execute 'reset role';
  execute 'set local role anon';
  j := public.coach_site_public();
  execute 'reset role';
  if (select count(*) from jsonb_array_elements(j -> 'posts') x where x ->> 'kind' = 'story') <> 1 then raise exception 'FAIL 3a: %', j; end if;
  if (select count(*) from jsonb_array_elements(j -> 'posts') x where x ->> 'kind' = 'thanks') <> 2 then raise exception 'FAIL 3b: %', j; end if;
  if j::text ~ 'test-s35b' then raise exception 'FAIL 3c: lộ email'; end if;
  raise exception 'ALL_OK';
end $$;
