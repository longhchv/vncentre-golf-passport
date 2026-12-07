-- Kiểm thử migration 20261208000006: trường "skills" (chuyên môn HLV tự chọn) trong cập nhật hồ sơ
do $$
declare ok boolean;
begin
  if public.coach_site_clean('profile', '{"skills":"putt,short,fit"}') ->> 'skills' <> 'putt,short,fit' then raise exception 'FAIL 1'; end if;
  ok := false;
  begin perform public.coach_site_clean('profile', '{"skills":"putt,<script>"}');
  exception when others then ok := sqlerrm = 'invalid_value: skills'; end;
  if not ok then raise exception 'FAIL 2: nhận mã lạ'; end if;
  ok := false;
  begin perform public.coach_site_clean('tip', '{"title":"a","body":"b","skills":"putt"}');
  exception when others then ok := sqlerrm like 'invalid_field%'; end;
  if not ok then raise exception 'FAIL 3: tip nhận skills'; end if;
  if public.coach_site_clean('profile', '{"fee":"500k"}') ->> 'fee' <> '500k' then raise exception 'FAIL 4'; end if;
  raise exception 'ALL_OK';
end $$;
