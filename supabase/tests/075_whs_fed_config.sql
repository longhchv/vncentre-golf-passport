-- App Handicap: Liên đoàn / Hiệp hội tự cấu hình (whs_fed_config_save / _delete, nhật ký, whs_setting với null = mặc định).
-- Toàn bộ dữ liệu thử bị huỷ ở cuối (khối kết thúc bằng raise 'ALL_OK' nên mọi thay đổi được hoàn tác).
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
  fa uuid := gen_random_uuid();   -- quản trị liên đoàn zt-cfg
  cm uuid := gen_random_uuid();   -- hội đồng handicap (không phải fed_admin)
  fb uuid := gen_random_uuid();   -- quản trị liên đoàn khác
  ux uuid := gen_random_uuid();   -- người dùng thường
  ok boolean; n int; v jsonb; d0 int;
begin
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at)
  select x, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test-cfg-' || x || '@example.test', now()
  from unnest(array[fa, cm, fb, ux]) x;
  insert into public.whs_federations (id, name, short, country) values ('zt-cfg', 'Test Config', 'TC', 'VN'), ('zt-cfg2', 'Test Config 2', 'TC2', 'LA');
  insert into public.whs_staff (user_id, federation_id, role) values (fa, 'zt-cfg', 'fed_admin'), (cm, 'zt-cfg', 'committee'), (fb, 'zt-cfg2', 'fed_admin');
  d0 := (select (value #>> '{}')::int from public.whs_settings where key = 'initMinHoles');

  -- 1. Quản trị liên đoàn lưu phiên bản từ hôm nay: mức tối thiểu + 25 mục + chống gian lận
  perform pg_temp.act_as(fa);
  perform public.whs_fed_config_save('zt-cfg', current_date,
    '{"min18": 14, "cert": "peer", "initMinHoles": 36, "peerAttestYouth": false, "lookupMinors": null}',
    '{"geo": "block", "maxDistM": 1500}', 'Thử cấu hình');
  if (public.whs_setting('zt-cfg', 'initMinHoles') #>> '{}')::int <> 36 then raise exception 'FAIL không áp dụng initMinHoles của liên đoàn'; end if;
  if (public.whs_setting('zt-cfg', 'peerAttestYouth') #>> '{}')::boolean is not false then raise exception 'FAIL không áp dụng peerAttestYouth'; end if;
  if (public.whs_setting('zt-cfg', 'lookupMinors')) is distinct from (select value from public.whs_settings where key = 'lookupMinors') then
    raise exception 'FAIL null phải dùng mặc định chung'; end if;
  if (public.whs_setting('zt-cfg2', 'initMinHoles') #>> '{}')::int <> d0 then raise exception 'FAIL liên đoàn khác bị ảnh hưởng'; end if;
  if public.whs_integrity('zt-cfg') ->> 'geo' <> 'block' or (public.whs_integrity('zt-cfg') ->> 'maxDistM')::int <> 1500
     or (public.whs_integrity('zt-cfg') ->> 'attestHours')::int <> 72 then
    raise exception 'FAIL chống gian lận: %', public.whs_integrity('zt-cfg'); end if;
  select count(*) into n from public.whs_fed_config_log where federation_id = 'zt-cfg' and action = 'save';
  if n <> 1 then raise exception 'FAIL không ghi nhật ký (% dòng)', n; end if;

  -- 2. Lưu lại trong ngày: thay phiên bản hôm nay; null = bỏ ghi đè, về mặc định chung
  perform public.whs_fed_config_save('zt-cfg', current_date, '{"min18": 14, "initMinHoles": null}');
  if (public.whs_setting('zt-cfg', 'initMinHoles') #>> '{}')::int <> d0 then raise exception 'FAIL null không trả về mặc định chung'; end if;
  select count(*) into n from public.whs_fed_configs where federation_id = 'zt-cfg';
  if n <> 1 then raise exception 'FAIL lưu trong ngày tạo thêm phiên bản (%)', n; end if;
  if public.whs_integrity('zt-cfg') ->> 'geo' <> 'block' then raise exception 'FAIL không gửi chống gian lận thì phải giữ nguyên'; end if;

  -- 3. Phiên bản tương lai chưa có hiệu lực; xoá được; phiên bản đang hiệu lực không xoá được
  perform public.whs_fed_config_save('zt-cfg', current_date + 10, '{"initMinHoles": 54}');
  if (public.whs_setting('zt-cfg', 'initMinHoles') #>> '{}')::int <> d0 then raise exception 'FAIL phiên bản tương lai áp dụng sớm'; end if;
  perform public.whs_fed_config_delete('zt-cfg', current_date + 10);
  ok := false;
  begin perform public.whs_fed_config_delete('zt-cfg', current_date); exception when others then ok := sqlerrm = 'version_already_effective'; end;
  if not ok then raise exception 'FAIL xoá được phiên bản đang hiệu lực'; end if;

  -- 4. Kiểm tra dữ liệu
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date - 1, '{"min18": 12}'); exception when others then ok := sqlerrm = 'effective_date_past'; end;
  if not ok then raise exception 'FAIL lưu được phiên bản ở quá khứ'; end if;
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date, '{"hackKey": 1}'); exception when others then ok := sqlerrm = 'unknown_key:hackKey'; end;
  if not ok then raise exception 'FAIL nhận khoá lạ'; end if;
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date, '{"initMinHoles": 60}'); exception when others then ok := sqlerrm = 'out_of_range:initMinHoles'; end;
  if not ok then raise exception 'FAIL nhận initMinHoles ngoài khoảng'; end if;
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date, '{"min18": "14"}'); exception when others then ok := sqlerrm = 'bad_type:min18'; end;
  if not ok then raise exception 'FAIL nhận sai kiểu dữ liệu'; end if;
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date, '{}', '{"geo": "maybe"}'); exception when others then ok := sqlerrm = 'out_of_range:geo'; end;
  if not ok then raise exception 'FAIL nhận giá trị geo lạ'; end if;

  -- 5. Phân quyền: hội đồng, quản trị liên đoàn khác, người dùng thường đều không lưu được
  foreach v in array array[to_jsonb(cm::text), to_jsonb(fb::text), to_jsonb(ux::text)] loop
    perform pg_temp.act_as((v #>> '{}')::uuid);
    ok := false;
    begin perform public.whs_fed_config_save('zt-cfg', current_date, '{"min18": 18}'); exception when others then ok := sqlerrm = 'forbidden'; end;
    if not ok then raise exception 'FAIL % lưu được cấu hình liên đoàn khác', v; end if;
  end loop;
  -- Không chèn thẳng vào bảng phiên bản (bỏ qua kiểm tra và nhật ký)
  perform pg_temp.act_as(fa);
  ok := false;
  begin insert into public.whs_fed_configs (federation_id, effective_from, values) values ('zt-cfg', current_date + 5, '{"min18": 18}');
  exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL chèn thẳng được vào whs_fed_configs'; end if;
  -- Nhật ký: hội đồng đọc được, người ngoài không; không sửa được
  perform pg_temp.act_as(cm);
  select count(*) into n from public.whs_fed_config_log where federation_id = 'zt-cfg';
  if n < 3 then raise exception 'FAIL hội đồng không đọc được nhật ký (%)', n; end if;
  perform pg_temp.act_as(ux);
  select count(*) into n from public.whs_fed_config_log where federation_id = 'zt-cfg';
  if n <> 0 then raise exception 'FAIL người ngoài đọc được nhật ký'; end if;
  perform pg_temp.act_as(null);
  ok := false;
  begin update public.whs_fed_config_log set note = 'sửa' where federation_id = 'zt-cfg'; exception when others then ok := sqlerrm = 'whs_fed_config_log_append_only'; end;
  if not ok then raise exception 'FAIL sửa được nhật ký'; end if;

  -- 6. Khách chưa đăng nhập không gọi được
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role anon';
  ok := false;
  begin perform public.whs_fed_config_save('zt-cfg', current_date, '{}'); exception when insufficient_privilege then ok := true; end;
  if not ok then raise exception 'FAIL khách gọi được whs_fed_config_save'; end if;
  execute 'reset role';

  raise exception 'ALL_OK';
end $$;
