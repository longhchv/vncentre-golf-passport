-- App Handicap: Liên đoàn / Hiệp hội tự cấu hình trên app (anh Long duyệt 01/12/2026)
-- Minh · 01/12/2026
--
-- • whs_fed_config_save: quản trị liên đoàn (fed_admin) hoặc admin nền tảng lưu một phiên bản cấu hình theo ngày hiệu lực
--   (25 mục tuỳ chọn WHS + các mức tối thiểu trong whs_settings) và cấu hình chống gian lận (whs_federations.integrity).
--   Chỉ lưu được từ hôm nay trở đi; phiên bản đã có hiệu lực ở quá khứ không sửa được.
-- • whs_fed_config_delete: xoá phiên bản chưa có hiệu lực (ngày hiệu lực sau hôm nay).
-- • whs_fed_config_log: nhật ký mọi lần lưu/xoá (ai, lúc nào, giá trị gì) – chỉ thêm, không sửa.
-- • whs_setting: giá trị null trong cấu hình liên đoàn nghĩa là "dùng mặc định chung" (để liên đoàn bỏ ghi đè được).
--
-- Chỉ THÊM / thay hàm whs_*; không chạm bảng hay hàm nào của Golf Passport. Chạy lại nhiều lần không lỗi.

begin;

-- Nhật ký cấu hình (chỉ thêm)
create table if not exists public.whs_fed_config_log (
  id uuid primary key default gen_random_uuid(),
  federation_id text not null references public.whs_federations(id),
  action text not null check (action in ('save', 'delete')),
  effective_from date,
  values jsonb,
  integrity_before jsonb,
  integrity_after jsonb,
  note text,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists whs_fed_config_log_fed on public.whs_fed_config_log (federation_id, created_at desc);
alter table public.whs_fed_config_log enable row level security;
drop policy if exists whs_fed_config_log_read on public.whs_fed_config_log;
create policy whs_fed_config_log_read on public.whs_fed_config_log for select to authenticated
  using (public.whs_is_fed_staff(federation_id, array['fed_admin', 'committee']));
create or replace function public.whs_fed_config_log_immutable() returns trigger language plpgsql as $$
begin raise exception 'whs_fed_config_log_append_only'; end $$;
drop trigger if exists whs_fed_config_log_no_change on public.whs_fed_config_log;
create trigger whs_fed_config_log_no_change before update or delete on public.whs_fed_config_log
  for each row execute function public.whs_fed_config_log_immutable();

-- Giá trị null trong cấu hình liên đoàn = dùng mặc định chung (whs_settings)
create or replace function public.whs_setting(p_fed text, p_key text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when f.v is null or jsonb_typeof(f.v) = 'null'
              then (select s.value from public.whs_settings s where s.key = p_key)
              else f.v end
  from (select (select c.values -> p_key from public.whs_fed_configs c
                where c.federation_id = p_fed and c.effective_from <= current_date and c.values ? p_key
                order by c.effective_from desc limit 1) as v) f
$$;

-- Khoá được phép trong một phiên bản cấu hình liên đoàn.
--   Mục tuỳ chọn WHS (engine): kiểu dữ liệu do app kiểm tra kỹ (validateCfg); máy chủ kiểm tra kiểu cơ bản.
--   Mức tối thiểu (whs_settings): số hoặc true/false, null = dùng mặc định chung.
create or replace function public.whs_fed_config_keys() returns table (key text, kind text, min_v numeric, max_v numeric)
language sql immutable as $$
  values
    -- 25 mục tuỳ chọn WHS + mục phụ của A2
    ('hiAdjClubs', 'text', null, null), ('formats', 'array', null, null), ('generalPlay', 'bool', null, null), ('nineHole', 'bool', null, null),
    ('preReg', 'bool', null, null), ('min18', 'num', 10, 18), ('min9', 'num', 7, 9), ('initEntry', 'text', null, null),
    ('cert', 'text', null, null), ('basis', 'text', null, null), ('nine', 'text', null, null), ('lowInit', 'object', null, null),
    ('fourBallIndiv', 'bool', null, null), ('crp', 'bool', null, null), ('reviewSanction', 'bool', null, null), ('upSanctionOver', 'num', 0, 5),
    ('inactive', 'array', null, null), ('prefLies', 'array', null, null), ('tempCond', 'bool', null, null), ('netPar', 'object', null, null),
    ('parAuthority', 'text', null, null), ('required', 'object', null, null), ('issuer', 'text', null, null), ('clubRules', 'text', null, null),
    ('display', 'text', null, null), ('annualReview', 'bool', null, null), ('mostLikely', 'text', null, null), ('allow', 'object', null, null),
    -- Mức tối thiểu & giới hạn (whs_settings)
    ('initMinHoles', 'setnum', 0, 54), ('initMinScores', 'setnum', 3, 20), ('minLen18', 'setnum', 0, 8000), ('minLen9', 'setnum', 0, 4000),
    ('maxHI', 'num', 0, 54),   -- dùng chung cho engine và whs_setting: không cho null
    ('peerAttestYouth', 'setbool', null, null), ('lookupMinors', 'setbool', null, null),
    ('simInitMinHoles', 'setnum', 0, 54), ('simInitMinScores', 'setnum', 3, 20), ('simMaxIndex', 'setnum', 0, 54),
    ('simAcceptGimme', 'setbool', null, null), ('simRequirePhoto', 'setbool', null, null), ('simConfirmHours', 'setnum', 1, 720),
    ('simMaxPostDays', 'setnum', 0, 3650), ('peerAttestSim', 'setbool', null, null)
$$;

-- Khoá chống gian lận (whs_federations.integrity, áp dụng ngay, không theo ngày)
create or replace function public.whs_integrity_keys() returns table (key text, kind text, min_v numeric, max_v numeric)
language sql immutable as $$
  values ('preRegGeneral', 'bool', null::numeric, null::numeric), ('geo', 'text', null, null), ('maxDistM', 'num', 100, 100000),
    ('minMinutes18', 'num', 0, 600), ('minMinutes9', 'num', 0, 300), ('submitHours', 'num', 1, 720),
    ('attestHours', 'num', 1, 720), ('cancelMinutes', 'num', 0, 240)
$$;

-- Kiểm tra một đối tượng jsonb theo danh sách khoá; trả lỗi đầu tiên (null = hợp lệ)
create or replace function public.whs_config_check(p_obj jsonb, p_integrity boolean) returns text
language plpgsql immutable set search_path = public as $$
declare k text; v jsonb; d record; t text;
begin
  if p_obj is null then return null; end if;
  if jsonb_typeof(p_obj) <> 'object' then return 'bad_values'; end if;
  if length(p_obj::text) > 20000 then return 'values_too_large'; end if;
  for k, v in select * from jsonb_each(p_obj) loop
    if p_integrity then select * into d from whs_integrity_keys() x where x.key = k;
    else select * into d from whs_fed_config_keys() x where x.key = k; end if;
    if d.key is null then return 'unknown_key:' || k; end if;
    t := jsonb_typeof(v);
    if d.kind in ('setnum', 'setbool') and t = 'null' then continue; end if;
    if d.kind in ('num', 'setnum') then
      if t <> 'number' then return 'bad_type:' || k; end if;
      if (d.min_v is not null and (v #>> '{}')::numeric < d.min_v) or (d.max_v is not null and (v #>> '{}')::numeric > d.max_v) then
        return 'out_of_range:' || k; end if;
    elsif d.kind in ('bool', 'setbool') then if t <> 'boolean' then return 'bad_type:' || k; end if;
    elsif d.kind = 'text' then if t <> 'string' then return 'bad_type:' || k; end if;
    elsif d.kind = 'array' then if t <> 'array' then return 'bad_type:' || k; end if;
    elsif d.kind = 'object' then if t <> 'object' then return 'bad_type:' || k; end if;
    end if;
  end loop;
  if p_integrity and p_obj ? 'geo' and (p_obj ->> 'geo') not in ('off', 'flag', 'block') then return 'out_of_range:geo'; end if;
  return null;
end $$;

-- Lưu một phiên bản cấu hình (và tuỳ chọn cấu hình chống gian lận)
create or replace function public.whs_fed_config_save(p_fed text, p_from date, p_values jsonb,
  p_integrity jsonb default null, p_note text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_err text; v_id uuid; v_before jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if not exists (select 1 from whs_federations where id = p_fed) then raise exception 'federation_not_found'; end if;
  if not whs_is_fed_staff(p_fed, array['fed_admin']) then raise exception 'forbidden'; end if;
  if p_from is null or p_from < current_date then raise exception 'effective_date_past'; end if;
  if p_values is null then raise exception 'bad_values'; end if;
  v_err := whs_config_check(p_values, false); if v_err is not null then raise exception '%', v_err; end if;
  v_err := whs_config_check(p_integrity, true); if v_err is not null then raise exception '%', v_err; end if;
  insert into whs_fed_configs (federation_id, effective_from, values, note, created_by)
  values (p_fed, p_from, p_values, left(p_note, 500), auth.uid())
  on conflict (federation_id, effective_from) do update
    set values = excluded.values, note = excluded.note, created_by = excluded.created_by, created_at = now()
  returning id into v_id;
  select integrity into v_before from whs_federations where id = p_fed;
  if p_integrity is not null then
    update whs_federations set integrity = p_integrity, updated_at = now() where id = p_fed;
  end if;
  insert into whs_fed_config_log (federation_id, action, effective_from, values, integrity_before, integrity_after, note)
  values (p_fed, 'save', p_from, p_values, v_before, coalesce(p_integrity, v_before), left(p_note, 500));
  return v_id;
end $$;

-- Xoá phiên bản chưa có hiệu lực
create or replace function public.whs_fed_config_delete(p_fed text, p_from date) returns void
language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if not whs_is_fed_staff(p_fed, array['fed_admin']) then raise exception 'forbidden'; end if;
  if p_from is null or p_from <= current_date then raise exception 'version_already_effective'; end if;
  delete from whs_fed_configs where federation_id = p_fed and effective_from = p_from returning values into v;
  if v is null then raise exception 'version_not_found'; end if;
  insert into whs_fed_config_log (federation_id, action, effective_from, values) values (p_fed, 'delete', p_from, v);
end $$;

-- Ghi phiên bản cấu hình phải đi qua whs_fed_config_save (có kiểm tra + nhật ký), không chèn thẳng vào bảng
drop policy if exists whs_cfg_insert on public.whs_fed_configs;

revoke execute on function public.whs_fed_config_save(text, date, jsonb, jsonb, text) from public, anon;
revoke execute on function public.whs_fed_config_delete(text, date) from public, anon;
revoke execute on function public.whs_config_check(jsonb, boolean) from public, anon;
grant execute on function public.whs_fed_config_save(text, date, jsonb, jsonb, text), public.whs_fed_config_delete(text, date),
  public.whs_fed_config_keys(), public.whs_integrity_keys() to authenticated;

insert into supabase_migrations.schema_migrations (version, name)
values ('20261201000001', 'whs_fed_config') on conflict (version) do nothing;

commit;
