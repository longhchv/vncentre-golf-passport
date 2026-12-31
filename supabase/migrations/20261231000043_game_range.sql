-- Spec 40 · Lịch sử buổi tập Driving Range theo mã VNC.
-- App tự tóm tắt: mỗi dòng là một nhóm (ngày, thiết bị đo, loại bóng, gậy, khoảng cách mục tiêu) trên một máy, gửi số cộng dồn nên gửi lại không bị cộng đôi.
-- Khoảng cách tính bằng yard thật, tốc độ bằng mph. target = 0 là tập không đặt mục tiêu.

create table if not exists public.game_range (
  student_id uuid not null references public.students(id),
  device_id uuid not null references public.game_devices(id),
  day date not null,
  src text not null check (src ~ '^[a-z0-9]{1,12}$'),        -- mevo, cam (camera iPhone), coach (HLV chấm), square, bravo…
  ball text not null check (ball ~ '^[a-z0-9]{1,8}$'),
  club text not null check (club ~ '^[a-z0-9]{1,4}$'),
  target numeric(5,1) not null check (target between 0 and 400),
  shots int not null check (shots > 0),
  hits int not null default 0,                                -- số cú rơi trong vòng mục tiêu
  carry numeric, carry_min numeric, carry_max numeric,
  miss numeric,                                               -- cách mục tiêu trung bình
  lat numeric,                                                -- lệch ngang trung bình, phải là dương
  ball_speed numeric, club_speed numeric,
  first_at timestamptz, last_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (student_id, device_id, day, src, ball, club, target)
);
create index if not exists game_range_day_idx on public.game_range (student_id, day desc);
alter table public.game_range enable row level security;
revoke all on public.game_range from anon, authenticated;

create or replace function public.game_num(v jsonb, k text, lo numeric, hi numeric)
returns numeric language sql immutable as $$
  select case when jsonb_typeof(v -> k) = 'number' then round(greatest(lo, least(hi, (v ->> k)::numeric)), 2) end
$$;

-- Gộp mọi máy (trừ máy p_skip nếu có) thành từng dòng theo ngày
create or replace function public.game_range_rows(p_student_id uuid, p_days int, p_skip uuid default null)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(to_jsonb(q) order by q.d desc, q.t0, q.tg), '[]'::jsonb) from (
    select r.day as d, r.src, r.ball as b, r.club as c, r.target as tg, sum(r.shots)::int as n, sum(r.hits)::int as h,
      round(sum(r.carry * r.shots) / nullif(sum(r.shots) filter (where r.carry is not null), 0), 1) as ca, min(r.carry_min) as lo, max(r.carry_max) as hi,
      round(sum(r.miss * r.shots) / nullif(sum(r.shots) filter (where r.miss is not null), 0), 1) as mi,
      round(sum(r.lat * r.shots) / nullif(sum(r.shots) filter (where r.lat is not null), 0), 1) as la,
      round(sum(r.ball_speed * r.shots) / nullif(sum(r.shots) filter (where r.ball_speed is not null), 0), 1) as bs,
      round(sum(r.club_speed * r.shots) / nullif(sum(r.shots) filter (where r.club_speed is not null), 0), 1) as cs,
      extract(epoch from min(r.first_at))::bigint as t0, extract(epoch from max(r.last_at))::bigint as t1,
      string_agg(distinct nullif(d.label, ''), ', ') as dv
    from public.game_range r join public.game_devices d on d.id = r.device_id
    where r.student_id = p_student_id and r.day > current_date - p_days and r.device_id is distinct from p_skip
    group by r.day, r.src, r.ball, r.club, r.target order by r.day desc limit 1500) q
$$;

-- App gửi các dòng đã đổi; n = 0 là đã xoá hết cú của dòng đó. p_pull: trả về buổi tập ghi từ máy khác để xem ngay trong app.
create or replace function public.game_range_sync(p_token_hash text, p_rows jsonb, p_pull boolean)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare d public.game_devices; v_st uuid; x jsonb; v_day date; v_tg numeric; v_n int; v_key text[];
begin
  select * into d from public.game_devices where token_hash = p_token_hash and revoked_at is null;
  v_st := case when d.id is not null then public.game_student(d.student_id) end;
  if v_st is null then return jsonb_build_object('error', 'unlinked'); end if;
  if jsonb_typeof(p_rows) = 'array' then
    for x in select * from jsonb_array_elements(p_rows) limit 400 loop
      if jsonb_typeof(x) <> 'object' or coalesce(x ->> 'd', '') !~ '^\d{4}-\d\d-\d\d$' or coalesce(x ->> 'src', '') !~ '^[a-z0-9]{1,12}$' or coalesce(x ->> 'b', '') !~ '^[a-z0-9]{1,8}$'
         or coalesce(x ->> 'c', '') !~ '^[a-z0-9]{1,4}$' or x ->> 'src' = 'try' then continue; end if;
      begin v_day := (x ->> 'd')::date; exception when others then continue; end;
      if v_day < current_date - 370 or v_day > current_date + 1 then continue; end if;
      v_tg := round(coalesce(public.game_num(x, 'tg', 0, 400), 0), 1); v_n := public.game_int(x, 'n', 2000);
      if v_n = 0 then
        delete from public.game_range where student_id = v_st and device_id = d.id and day = v_day and src = x ->> 'src' and ball = x ->> 'b' and club = x ->> 'c' and target = v_tg;
        continue;
      end if;
      insert into public.game_range (student_id, device_id, day, src, ball, club, target, shots, hits, carry, carry_min, carry_max, miss, lat, ball_speed, club_speed, first_at, last_at)
      values (v_st, d.id, v_day, x ->> 'src', x ->> 'b', x ->> 'c', v_tg, v_n, case when v_tg > 0 then least(v_n, public.game_int(x, 'h', 2000)) else 0 end,
        public.game_num(x, 'ca', 0, 500), public.game_num(x, 'lo', 0, 500), public.game_num(x, 'hi', 0, 500), public.game_num(x, 'mi', 0, 500), public.game_num(x, 'la', -300, 300),
        public.game_num(x, 'bs', 0, 250), public.game_num(x, 'cs', 0, 180), to_timestamp(public.game_num(x, 't0', 1700000000, 4000000000)), to_timestamp(public.game_num(x, 't1', 1700000000, 4000000000)))
      on conflict (student_id, device_id, day, src, ball, club, target) do update set shots = excluded.shots, hits = excluded.hits, carry = excluded.carry, carry_min = excluded.carry_min,
        carry_max = excluded.carry_max, miss = excluded.miss, lat = excluded.lat, ball_speed = excluded.ball_speed, club_speed = excluded.club_speed, first_at = excluded.first_at, last_at = excluded.last_at, updated_at = now();
    end loop;
  end if;
  return jsonb_build_object('ok', true) || case when p_pull then jsonb_build_object('rows', public.game_range_rows(v_st, 180, d.id)) else '{}'::jsonb end;
end $$;

-- Trang Golf Passport: bố mẹ (hoặc chính học viên), và thầy cô có quyền xem một lớp mà học viên đang học
create or replace function public.game_range_history(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not (public.game_can_link(p_student_id) or exists (
    select 1 from public.enrollments e where e.student_id = p_student_id and e.status = 'active' and public.can_view_class(e.class_id))) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return (select jsonb_build_object('name', s.full_name, 'code', s.student_code, 'rows', public.game_range_rows(s.id, 370)) from public.students s where s.id = p_student_id);
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.game_num(jsonb, text, numeric, numeric)', 'public.game_range_rows(uuid, int, uuid)', 'public.game_range_sync(text, jsonb, boolean)'] loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated'; execute 'grant execute on function ' || f || ' to service_role';
  end loop;
  revoke all on function public.game_range_history(uuid) from public, anon; grant execute on function public.game_range_history(uuid) to authenticated, service_role;
end $$;
