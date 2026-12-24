-- Kiểm thử lịch giải sắp tới (migration 20261224000041).
do $$
declare v jsonb; ok boolean := false;
begin
  insert into public.golftre_items (kind, data) values
    ('event', jsonb_build_object('n', 'Test đã qua', 'd', to_char(public.vn_today() - 1, 'YYYY-MM-DD'))),
    ('event', jsonb_build_object('n', 'Test hôm nay', 'd', to_char(public.vn_today(), 'YYYY-MM-DD'), 'links', '[["x","javascript:alert(1)"]]'::jsonb)),
    ('event', jsonb_build_object('n', 'Test chưa chốt ngày', 'd', ''));
  insert into public.golftre_items (kind, data, published) values ('event', jsonb_build_object('n', 'Test đã ẩn', 'd', '2099-01-01'), false);
  execute 'set local role authenticated';
  v := public.upcoming_events();
  execute 'reset role';
  if exists (select 1 from jsonb_array_elements(v) x where x ->> 'name' in ('Test đã qua', 'Test đã ẩn')) then raise exception 'FAIL: hiện giải đã qua hoặc đã ẩn'; end if;
  if not exists (select 1 from jsonb_array_elements(v) x where x ->> 'name' = 'Test hôm nay' and x ->> 'link' is null) then raise exception 'FAIL: giải hôm nay / link lạ'; end if;
  if v -> -1 ->> 'date' is not null then raise exception 'FAIL: giải chưa chốt ngày phải ở cuối'; end if;
  execute 'set local role anon';
  begin perform public.upcoming_events(); exception when insufficient_privilege then ok := true; end;
  execute 'reset role';
  if not ok then raise exception 'FAIL: khách chưa đăng nhập gọi được'; end if;
  raise exception 'ALL_OK';
end $$;
