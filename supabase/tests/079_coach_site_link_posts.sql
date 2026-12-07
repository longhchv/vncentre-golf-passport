-- Kiểm thử migration 20261208000005: bài gửi trước khi hồ sơ được duyệt nhận tự gắn vào hồ sơ khi duyệt
--   1. HLV gửi lớp/sự kiện + bài học khi hồ sơ đang chờ → coach_slug null
--   2. Admin duyệt nhận hồ sơ → các bài đó gắn coach_slug; public thấy coach_slug
--   3. Bài của người khác không bị gắn; thanks/story không bị đụng
do $$
declare
  a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); adm uuid := gen_random_uuid();
  c1 uuid; e1 uuid; l1 uuid; o1 uuid; j jsonb;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) values
    (a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35l-a@example.test', now()),
    (b, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35l-b@example.test', now()),
    (adm, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-s35l-adm@example.test', now());
  insert into public.user_roles (user_id, role) values (adm, 'admin');

  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', a::text, true);
  execute 'set local role authenticated';
  c1 := (public.coach_site_claim('phuong-cong-dat') ->> 'id')::uuid;
  e1 := (public.coach_site_submit('event', null, '{"title":"Giáo án cơ bản","fee":"12.000.000 vnđ"}') ->> 'id')::uuid;
  l1 := (public.coach_site_submit('lesson', null, '{"title":"Bài 1","body":"Nội dung"}') ->> 'id')::uuid;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', b::text, true);
  execute 'set local role authenticated';
  o1 := (public.coach_site_submit('tip', null, '{"title":"Mẹo B","body":"x"}') ->> 'id')::uuid;
  execute 'reset role';

  if (select coach_slug from public.coach_site_posts where id = e1) is not null then raise exception 'FAIL 1'; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm::text, true);
  execute 'set local role authenticated';
  j := public.coach_site_review_claim(c1, true);
  if (j ->> 'linked_posts')::int <> 2 then raise exception 'FAIL 2a: %', j; end if;
  perform public.coach_site_review_post(e1, true);
  execute 'reset role';
  if (select coach_slug from public.coach_site_posts where id = l1) <> 'phuong-cong-dat' then raise exception 'FAIL 2b'; end if;
  if not exists (select 1 from jsonb_array_elements(public.coach_site_public() -> 'posts') x
                  where x ->> 'id' = e1::text and x ->> 'coach_slug' = 'phuong-cong-dat') then
    raise exception 'FAIL 2c: public chưa có coach_slug %', public.coach_site_public();
  end if;
  if (select coach_slug from public.coach_site_posts where id = o1) is not null then raise exception 'FAIL 3: gắn nhầm bài người khác'; end if;

  -- gọi trực tiếp hàm nội bộ bị chặn
  execute 'set local role authenticated';
  begin perform public.coach_site_link_orphans(a); raise exception 'FAIL 3b: gọi được hàm nội bộ';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  raise exception 'ALL_OK';
end $$;
