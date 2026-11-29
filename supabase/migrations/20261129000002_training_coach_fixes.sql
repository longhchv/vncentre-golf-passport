-- Sửa sau buổi kiểm tra trải nghiệm HLV nước ngoài (anh Long chốt 29/11/2026).
-- 1. Tăng tốc trước giải: lưu ngày kế hoạch bắt đầu (starts_on) để chặng không nằm trong quá khứ.
--    Gói dài hơn số ngày còn lại → app co các chặng theo tỉ lệ của gói, bắt đầu từ starts_on (src/features/training/boost.ts, fitPhases).
--    Lưu lại kế hoạch cùng giải, cùng gói thì giữ ngày bắt đầu cũ (không dồn lại chặng giữa chừng).
-- 2. Đơn vị yard trong nội dung tiếng Anh: "10 y" → "10 yd" (chỉ cột *_en và khoá *_en / "en" trong jsonb; tiếng Việt giữ "y").
-- Chỉ thêm cột, thay thân một hàm và sửa chữ tiếng Anh. Không xoá dữ liệu. Chạy lại nhiều lần không sao.

-------------------------------------------------------------------------------
-- 1. Ngày bắt đầu kế hoạch Tăng tốc
-------------------------------------------------------------------------------
alter table public.training_boost_plans add column if not exists starts_on date;

-- Kế hoạch đang có: bắt đầu = ngày thi trừ độ dài gói, nhưng không sớm hơn ngày lập kế hoạch
update public.training_boost_plans bp
set starts_on = greatest(bp.event_date - coalesce((select sum(value::int)::int from public.training_boost_packages p, jsonb_each_text(p.phases)
                                                     where p.code = bp.package_code), 0),
                         (bp.created_at at time zone 'Asia/Ho_Chi_Minh')::date)
where bp.starts_on is null;

create or replace function public.training_set_boost_plan(p_student_id uuid, p_package text, p_event_name text, p_event_date date,
  p_course_name text, p_holes int, p_days int[], p_minutes_per_day int, p_places text[], p_weak_areas text[])
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare pk public.training_boost_packages; v_age int := public.training_student_age(p_student_id); v_id uuid; v_total int;
begin
  if not public.training_keep_can_edit(p_student_id) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into pk from public.training_boost_packages where code = p_package and is_active;
  if pk.id is null then raise exception 'invalid_package' using errcode = '22023'; end if;
  if v_age is not null and (v_age < pk.min_age or v_age > pk.max_age) then raise exception 'package_not_for_age' using errcode = '22023'; end if;
  if p_event_date <= public.vn_today() then raise exception 'event_in_past' using errcode = '22023'; end if;
  if exists (select 1 from unnest(p_weak_areas) w where not exists (select 1 from public.training_keep_split s where s.code = w)) then
    raise exception 'invalid_area' using errcode = '22023';
  end if;
  select coalesce(sum(value::int), 0) into v_total from jsonb_each_text(pk.phases);
  insert into public.training_boost_plans (student_id, package_code, event_name, event_date, course_name, holes, days, minutes_per_day,
                                           places, weak_areas, status, updated_by, starts_on)
  values (p_student_id, p_package, btrim(p_event_name), p_event_date, nullif(btrim(coalesce(p_course_name, '')), ''), coalesce(p_holes, 18),
          (select array_agg(distinct d order by d) from unnest(p_days) d), p_minutes_per_day,
          (select array_agg(distinct x order by x) from unnest(p_places) x),
          (select array_agg(distinct w) from unnest(p_weak_areas) w), 'active',
          case when exists (select 1 from public.profiles where user_id = auth.uid()) then auth.uid() end,
          greatest(p_event_date - v_total, public.vn_today()))
  on conflict (student_id) do update
  set package_code = excluded.package_code, event_name = excluded.event_name, event_date = excluded.event_date,
      course_name = excluded.course_name, holes = excluded.holes, days = excluded.days, minutes_per_day = excluded.minutes_per_day,
      places = excluded.places, weak_areas = excluded.weak_areas, status = 'active', updated_by = excluded.updated_by,
      hole_notes = case when training_boost_plans.event_date = excluded.event_date then training_boost_plans.hole_notes else '{}' end,
      starts_on = case when training_boost_plans.status = 'active' and training_boost_plans.event_date = excluded.event_date
                         and training_boost_plans.package_code = excluded.package_code and training_boost_plans.starts_on is not null
                       then training_boost_plans.starts_on else excluded.starts_on end
  returning id into v_id;
  return v_id;
end $$;

-------------------------------------------------------------------------------
-- 2. "y" → "yd" trong nội dung tiếng Anh của mục Tập luyện
-------------------------------------------------------------------------------
create or replace function pg_temp.yd(t text) returns text language sql immutable as $$
  select regexp_replace(t, '([0-9])(\s?)y(?![A-Za-z])', '\1\2yd', 'g')
$$;

-- Đi qua jsonb: chỉ sửa chuỗi nằm trong khoá *_en / "en" (hoặc cả cột khi cột là *_en)
create or replace function pg_temp.yd_json(j jsonb, en boolean) returns jsonb language plpgsql immutable as $$
declare out jsonb; k text; v jsonb; e jsonb;
begin
  case jsonb_typeof(j)
    when 'string' then
      return case when en then to_jsonb(pg_temp.yd(j #>> '{}')) else j end;
    when 'array' then
      out := '[]'::jsonb;
      for e in select x from jsonb_array_elements(j) x loop out := out || jsonb_build_array(pg_temp.yd_json(e, en)); end loop;
      return out;
    when 'object' then
      out := '{}'::jsonb;
      for k, v in select * from jsonb_each(j) loop
        out := out || jsonb_build_object(k, pg_temp.yd_json(v, en or k like '%\_en' or k = 'en'));
      end loop;
      return out;
    else
      return j;
  end case;
end $$;

do $$
declare c record; n bigint; total bigint := 0;
begin
  for c in
    select table_name, column_name, data_type from information_schema.columns
    where table_schema = 'public' and table_name like 'training\_%' and data_type in ('text', 'jsonb')
      and (column_name like '%\_en' or data_type = 'jsonb')
  loop
    if c.data_type = 'text' then
      execute format('update public.%I set %I = pg_temp.yd(%I) where %I ~ %L', c.table_name, c.column_name, c.column_name, c.column_name,
                     '[0-9]\s?y([^A-Za-z]|$)');
    else
      execute format('update public.%I set %I = pg_temp.yd_json(%I, %L) where %I::text ~ %L and %I is distinct from pg_temp.yd_json(%I, %L)',
                     c.table_name, c.column_name, c.column_name, c.column_name like '%\_en', c.column_name, '[0-9]\s?y([^A-Za-z]|$)',
                     c.column_name, c.column_name, c.column_name like '%\_en');
    end if;
    get diagnostics n = row_count;
    if n > 0 then raise notice '%.%: % dòng', c.table_name, c.column_name, n; end if;
    total := total + n;
  end loop;
  raise notice 'Đổi y → yd: tổng % dòng', total;
end $$;
