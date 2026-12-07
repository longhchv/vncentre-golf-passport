-- coach.vncentre.net: HLV tự chọn chuyên môn (thẻ "Tìm nhanh theo chuyên môn") trong mẫu cập nhật hồ sơ.
-- Thêm trường "skills" cho loại profile: chuỗi mã cách nhau bằng dấu phẩy, chỉ nhận mã đã định.
-- Hiện lên trang chỉ sau khi VN Centre duyệt (như mọi cập nhật hồ sơ).
create or replace function public.coach_site_clean(p_kind text, p jsonb)
returns jsonb language plpgsql immutable set search_path = public as $$
declare
  k text; v jsonb; out jsonb := '{}'::jsonb; lim int;
  allowed jsonb := case p_kind
    when 'profile' then '{"intro":2000,"fee":300,"schedule":500,"place":300,"area":200,"langs":200,"specialties":500,
                          "online":0,"zalo":30,"facebook":300,"website":300,"email":120,"achievements":2000,
                          "certs_new":1500,"other":2000,"skills":200}'::jsonb
    when 'tip' then '{"title":150,"group":40,"level":40,"body":6000,"video":300}'::jsonb
    when 'lesson' then '{"title":150,"audience":200,"duration":100,"body":6000,"video":300}'::jsonb
    when 'event' then '{"title":150,"date":100,"place":300,"province":60,"fee":200,"audience":200,"body":3000,"register":300}'::jsonb
    when 'story' then '{"title":150,"student":150,"before":300,"after":300,"duration":100,"body":3000,"video":300,"consent":0}'::jsonb
    when 'thanks' then '{"message":1500,"from_label":120,"relation":60}'::jsonb
  end;
begin
  if allowed is null then raise exception 'invalid_kind' using errcode = '22023'; end if;
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'invalid_payload' using errcode = '22023'; end if;
  for k, v in select * from jsonb_each(p) loop
    if not allowed ? k then raise exception 'invalid_field: %', k using errcode = '22023'; end if;
    lim := (allowed ->> k)::int;
    if lim = 0 then
      if jsonb_typeof(v) <> 'boolean' then raise exception 'invalid_value: %', k using errcode = '22023'; end if;
      out := out || jsonb_build_object(k, v);
    elsif jsonb_typeof(v) = 'string' then
      if char_length(v #>> '{}') > lim then raise exception 'too_long: %', k using errcode = '22023'; end if;
      if btrim(v #>> '{}') <> '' then out := out || jsonb_build_object(k, btrim(v #>> '{}')); end if;
    elsif jsonb_typeof(v) <> 'null' then
      raise exception 'invalid_value: %', k using errcode = '22023';
    end if;
  end loop;
  -- Đường dẫn phải là https
  foreach k in array array['facebook', 'website', 'video', 'register'] loop
    if out ? k and (out ->> k) !~* '^https://[^\s<>"]+$' then raise exception 'invalid_url: %', k using errcode = '22023'; end if;
  end loop;
  if out ? 'zalo' and (out ->> 'zalo') !~ '^[0-9+ .]{8,20}$' then raise exception 'invalid_value: zalo' using errcode = '22023'; end if;
  if out ? 'email' and (out ->> 'email') !~ '^[^\s@]+@[^\s@]+\.[^\s@]{2,}$' then raise exception 'invalid_value: email' using errcode = '22023'; end if;
  if p_kind in ('tip', 'lesson', 'event', 'story') and (not out ? 'title' or (p_kind <> 'event' and not out ? 'body')) then
    raise exception 'missing_title_or_body' using errcode = '22023';
  end if;
  -- Câu chuyện học viên: HLV xác nhận đã có đồng ý của học viên / phụ huynh
  if p_kind = 'story' and (out -> 'consent') is distinct from 'true'::jsonb then
    raise exception 'missing_consent' using errcode = '22023';
  end if;
  if p_kind = 'thanks' and not out ? 'message' then raise exception 'missing_message' using errcode = '22023'; end if;
  -- Chuyên môn: chỉ các mã đã định
  if out ? 'skills' and exists (select 1 from unnest(string_to_array(out ->> 'skills', ',')) s
       where btrim(s) not in ('putt', 'short', 'fit', 'data', 'kids', 'match', 'mind', 'lefty', 'swing', 'rules')) then
    raise exception 'invalid_value: skills' using errcode = '22023';
  end if;
  if out = '{}'::jsonb then raise exception 'empty_payload' using errcode = '22023'; end if;
  return out;
end $$;
