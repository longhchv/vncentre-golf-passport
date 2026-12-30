-- Spec 40 · Nối app VN Centre Golf Simulator (và Hiệp sĩ Golf) với mã VNC: đồng bộ mức một.
-- App game chỉ giữ một khoá máy (token) gắn với đúng một học viên, chỉ đọc/ghi được dữ liệu game của học viên đó.
-- Bố mẹ (hoặc chính học viên có tài khoản) đồng ý nối trên app.vncentre.net/noi-game. Máy chủ chỉ lưu mã băm của khoá.
-- Mọi bảng đóng RLS; app game đi qua Edge Function game-bridge (service_role), trang Golf Passport đi qua hàm game_*.
-- Cấp độ trong game KHÔNG phải level Golf Passport: không hàm nào ở đây ghi vào level, điểm thưởng hay chứng nhận.

create table if not exists public.game_link_codes (
  code text primary key check (code ~ '^[2-9A-HJKMNP-Z]{8}$'),
  poll_hash text not null unique,
  label text not null default '',
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '15 minutes',
  student_id uuid references public.students(id),
  approved_by uuid,
  used_at timestamptz
);
create table if not exists public.game_devices (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id),
  token_hash text not null unique,
  label text not null default '',
  approved_by uuid,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz
);
create index if not exists game_devices_student_idx on public.game_devices (student_id) where revoked_at is null;
create table if not exists public.game_saves (
  student_id uuid not null references public.students(id),
  slot text not null check (slot in ('knight', 'pets')),
  data jsonb not null,
  rev int not null default 1,
  device_id uuid references public.game_devices(id),
  updated_at timestamptz not null default now(),
  primary key (student_id, slot)
);
create table if not exists public.game_records (
  student_id uuid not null references public.students(id),
  game text not null check (game ~ '^[a-z0-9]{1,12}$'),
  rec text not null check (length(rec) between 1 and 40),
  score numeric not null,
  low boolean not null default false,             -- true: càng ít càng tốt (số quả bóng)
  at timestamptz not null default now(),
  primary key (student_id, game, rec)
);
-- Số liệu tập mỗi ngày của từng máy; cộng các máy lại là của học viên
create table if not exists public.game_days (
  student_id uuid not null references public.students(id),
  device_id uuid not null references public.game_devices(id),
  day date not null,
  shots int not null default 0,
  hits int not null default 0,
  answers int not null default 0,
  correct int not null default 0,
  primary key (student_id, device_id, day)
);
create table if not exists public.game_profiles (
  student_id uuid primary key references public.students(id),
  nick text not null default '',
  level int not null default 1,
  title text not null default '',
  stars int not null default 0,
  updated_at timestamptz not null default now()
);

do $$
declare t text;
begin
  foreach t in array array['game_link_codes', 'game_devices', 'game_saves', 'game_records', 'game_days', 'game_profiles'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

create or replace function public.game_int(v jsonb, k text, hi int)
returns int language sql immutable as $$
  select case when jsonb_typeof(v -> k) = 'number' then greatest(0, least(hi, round((v ->> k)::numeric)))::int else 0 end
$$;

-- Hồ sơ đã gộp thì theo hồ sơ đích
create or replace function public.game_student(p uuid)
returns uuid language sql stable security definer set search_path = public as $$
  with recursive r as (
    select id, merged_into_student_id, deleted_at, 1 as n from public.students where id = p
    union all select s.id, s.merged_into_student_id, s.deleted_at, r.n + 1 from public.students s join r on s.id = r.merged_into_student_id where r.n < 6)
  select id from r where merged_into_student_id is null and deleted_at is null limit 1
$$;

-------------------------------------------------------------------------------
-- Phần app game gọi (chỉ service_role, qua Edge Function game-bridge)
-------------------------------------------------------------------------------
create or replace function public.game_link_start(p_code text, p_poll_hash text, p_label text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  delete from public.game_link_codes where expires_at < now() - interval '1 day';
  if (select count(*) from public.game_link_codes where expires_at > now() and used_at is null) >= 3000 then
    return jsonb_build_object('error', 'busy');
  end if;
  insert into public.game_link_codes (code, poll_hash, label) values (p_code, p_poll_hash, left(btrim(coalesce(p_label, '')), 40))
  on conflict do nothing;
  if not found then return jsonb_build_object('error', 'retry'); end if;
  return jsonb_build_object('ok', true, 'expires_in', 900);
end $$;

create or replace function public.game_link_poll(p_poll_hash text, p_token_hash text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.game_link_codes; v_st uuid;
begin
  select * into c from public.game_link_codes where poll_hash = p_poll_hash for update;
  if c.code is null or c.used_at is not null or c.expires_at < now() then return jsonb_build_object('status', 'expired'); end if;
  if c.student_id is null then return jsonb_build_object('status', 'wait'); end if;
  v_st := public.game_student(c.student_id);
  if v_st is null then return jsonb_build_object('status', 'expired'); end if;
  update public.game_link_codes set used_at = now() where code = c.code;
  insert into public.game_devices (student_id, token_hash, label, approved_by) values (v_st, p_token_hash, c.label, c.approved_by);
  return (select jsonb_build_object('status', 'ok', 'code', s.student_code, 'name', regexp_replace(btrim(s.full_name), '^.*\s', ''))
          from public.students s where s.id = v_st);
end $$;

-- p: { saves: { knight?: { base, data? }, pets?: {...} }, records: [{ g, k, v, low }], days: [{ d, s, h, a, c }], prof: { nick, level, title, stars } }
-- base là số bản mà máy đang có. Trùng bản trên máy chủ thì ghi đè; máy khác đã ghi trước thì trả bản trên máy chủ để app tự gộp rồi gửi lại.
create or replace function public.game_sync(p_token_hash text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  d public.game_devices; v_st uuid; k text; x jsonb; s public.game_saves; v_base int; v_out jsonb := '{}'::jsonb; v_day date; n int := 0;
begin
  select * into d from public.game_devices where token_hash = p_token_hash and revoked_at is null for update;
  if d.id is null then return jsonb_build_object('error', 'unlinked'); end if;
  v_st := public.game_student(d.student_id);
  if v_st is null then return jsonb_build_object('error', 'unlinked'); end if;
  update public.game_devices set last_seen_at = now(), student_id = v_st where id = d.id;

  foreach k in array array['knight', 'pets'] loop
    x := p -> 'saves' -> k;
    if jsonb_typeof(x) is distinct from 'object' then continue; end if;
    v_base := public.game_int(x, 'base', 2000000000);
    select * into s from public.game_saves where student_id = v_st and slot = k for update;
    if jsonb_typeof(x -> 'data') = 'object' and (s.student_id is null or s.rev = v_base) then
      if octet_length((x -> 'data')::text) > 700000 then return jsonb_build_object('error', 'too_large'); end if;
      insert into public.game_saves (student_id, slot, data, rev, device_id) values (v_st, k, x -> 'data', greatest(1, v_base + 1), d.id)
      on conflict (student_id, slot) do update set data = excluded.data, rev = game_saves.rev + 1, device_id = d.id, updated_at = now()
        where game_saves.rev = v_base
      returning * into s;
      if s.rev is null then return jsonb_build_object('error', 'retry'); end if;
      v_out := v_out || jsonb_build_object(k, jsonb_build_object('rev', s.rev, 'saved', true));
    elsif s.student_id is null then
      v_out := v_out || jsonb_build_object(k, jsonb_build_object('rev', 0));
    elsif s.rev = v_base then
      v_out := v_out || jsonb_build_object(k, jsonb_build_object('rev', s.rev));
    else
      v_out := v_out || jsonb_build_object(k, jsonb_build_object('rev', s.rev, 'data', s.data));
    end if;
  end loop;

  if jsonb_typeof(p -> 'records') = 'array' then
    for x in select * from jsonb_array_elements(p -> 'records') limit 600 loop
      if jsonb_typeof(x -> 'v') <> 'number' or coalesce(x ->> 'g', '') !~ '^[a-z0-9]{1,12}$' or length(coalesce(x ->> 'k', '')) not between 1 and 40
         or abs((x ->> 'v')::numeric) > 1000000 then continue; end if;
      insert into public.game_records (student_id, game, rec, score, low) values (v_st, x ->> 'g', x ->> 'k', (x ->> 'v')::numeric, coalesce(x ->> 'low', '') = 'true')
      on conflict (student_id, game, rec) do update set score = excluded.score, at = now()
        where case when game_records.low then excluded.score < game_records.score else excluded.score > game_records.score end;
    end loop;
  end if;

  if jsonb_typeof(p -> 'days') = 'array' then
    for x in select * from jsonb_array_elements(p -> 'days') limit 62 loop
      if coalesce(x ->> 'd', '') !~ '^\d{4}-\d\d-\d\d$' then continue; end if;
      begin v_day := (x ->> 'd')::date; exception when others then continue; end;
      if v_day < current_date - 62 or v_day > current_date + 1 then continue; end if;
      insert into public.game_days (student_id, device_id, day, shots, hits, answers, correct)
      values (v_st, d.id, v_day, public.game_int(x, 's', 2000), least(public.game_int(x, 'h', 2000), public.game_int(x, 's', 2000)),
              public.game_int(x, 'a', 1000), least(public.game_int(x, 'c', 1000), public.game_int(x, 'a', 1000)))
      on conflict (student_id, device_id, day) do update set
        shots = greatest(game_days.shots, excluded.shots), hits = greatest(game_days.hits, excluded.hits),
        answers = greatest(game_days.answers, excluded.answers), correct = greatest(game_days.correct, excluded.correct);
    end loop;
  end if;

  x := p -> 'prof';
  if jsonb_typeof(x) = 'object' then
    insert into public.game_profiles (student_id, nick, level, title, stars)
    values (v_st, left(btrim(coalesce(x ->> 'nick', '')), 24), greatest(1, public.game_int(x, 'level', 100)), left(btrim(coalesce(x ->> 'title', '')), 40), public.game_int(x, 'stars', 10000))
    on conflict (student_id) do update set nick = excluded.nick, title = case when excluded.level >= game_profiles.level then excluded.title else game_profiles.title end,
      level = greatest(game_profiles.level, excluded.level), stars = greatest(game_profiles.stars, excluded.stars), updated_at = now();
  end if;

  return jsonb_build_object('ok', true, 'saves', v_out,
    'code', (select student_code from public.students where id = v_st),
    'name', (select regexp_replace(btrim(full_name), '^.*\s', '') from public.students where id = v_st),
    'records', coalesce((select jsonb_agg(jsonb_build_object('g', game, 'k', rec, 'v', score, 'low', low)) from public.game_records where student_id = v_st), '[]'::jsonb));
end $$;

create or replace function public.game_unlink(p_token_hash text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  update public.game_devices set revoked_at = now() where token_hash = p_token_hash and revoked_at is null;
  return jsonb_build_object('ok', true);
end $$;

-------------------------------------------------------------------------------
-- Phần trang Golf Passport gọi (đã đăng nhập)
-------------------------------------------------------------------------------
create or replace function public.game_can_link(p_student_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (coalesce(public.my_student_id() = p_student_id, false) or exists (
    select 1 from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
    where sg.student_id = p_student_id and g.user_id = auth.uid() and sg.status = 'active' and sg.can_manage and sg.deleted_at is null and g.deleted_at is null))
$$;

create or replace function public.game_link_info(p_code text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c public.game_link_codes;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into c from public.game_link_codes where code = upper(regexp_replace(coalesce(p_code, ''), '[^0-9A-Za-z]', '', 'g'));
  if c.code is null then return jsonb_build_object('status', 'not_found'); end if;
  if c.expires_at < now() then return jsonb_build_object('status', 'expired'); end if;
  if c.used_at is not null or c.student_id is not null then return jsonb_build_object('status', 'used'); end if;
  return jsonb_build_object('status', 'ok', 'label', c.label);
end $$;

create or replace function public.game_link_approve(p_code text, p_student_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^0-9A-Za-z]', '', 'g')); v_label text;
begin
  if not public.game_can_link(p_student_id) then raise exception 'forbidden' using errcode = '42501'; end if;
  if (select count(*) from public.game_devices where student_id = p_student_id and revoked_at is null) >= 10 then
    return jsonb_build_object('error', 'too_many_devices');
  end if;
  update public.game_link_codes set student_id = p_student_id, approved_by = auth.uid()
  where code = v_code and student_id is null and used_at is null and expires_at > now() returning label into v_label;
  if not found then return jsonb_build_object('error', 'code_invalid'); end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'game.link', 'student', p_student_id, jsonb_build_object('device', v_label));
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.game_device_revoke(p_device_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_st uuid;
begin
  select student_id into v_st from public.game_devices where id = p_device_id and revoked_at is null;
  if v_st is null or not public.game_can_link(v_st) then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.game_devices set revoked_at = now() where id = p_device_id;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after) values (auth.uid(), 'game.unlink', 'student', v_st, jsonb_build_object('device_id', p_device_id));
  return jsonb_build_object('ok', true);
end $$;

-- Bảy ngày gần nhất tính cả hôm nay (giờ Việt Nam)
create or replace function public.game_summary(p_student_id uuid)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('nick', p.nick, 'level', p.level, 'title', p.title, 'stars', p.stars,
    'last_day', (select max(day) from public.game_days where student_id = p_student_id and shots + answers > 0),
    'days7', w.d, 'shots7', w.s, 'hits7', w.h, 'answers7', w.a, 'correct7', w.c)
  from (select 1) o left join public.game_profiles p on p.student_id = p_student_id
  cross join (select count(distinct day) filter (where shots + answers > 0) d, coalesce(sum(shots), 0) s, coalesce(sum(hits), 0) h, coalesce(sum(answers), 0) a, coalesce(sum(correct), 0) c
              from public.game_days where student_id = p_student_id and day > (now() at time zone 'Asia/Ho_Chi_Minh')::date - 7) w
$$;

create or replace function public.game_my_people()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student_id', s.id, 'full_name', s.full_name, 'student_code', s.student_code, 'grade_class', s.current_grade_class,
      'summary', public.game_summary(s.id),
      'devices', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'label', d.label, 'created_at', d.created_at, 'last_seen_at', d.last_seen_at) order by d.last_seen_at desc), '[]'::jsonb)
                  from public.game_devices d where d.student_id = s.id and d.revoked_at is null)) order by s.full_name), '[]'::jsonb)
  from public.students s
  where s.deleted_at is null and s.merged_into_student_id is null
    and s.id in (select sg.student_id from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
                 where g.user_id = auth.uid() and sg.status = 'active' and sg.can_manage and sg.deleted_at is null and g.deleted_at is null
                 union select public.my_student_id())
$$;

create or replace function public.game_class_board(p_class_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.can_view_class(p_class_id) then raise exception 'forbidden' using errcode = '42501'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('student_id', s.id, 'full_name', s.full_name, 'student_code', s.student_code, 'grade_class', s.current_grade_class,
      'linked', exists (select 1 from public.game_devices d where d.student_id = s.id and d.revoked_at is null), 'summary', public.game_summary(s.id)) order by s.full_name), '[]'::jsonb)
    from public.enrollments e join public.students s on s.id = e.student_id and s.deleted_at is null and s.merged_into_student_id is null
    where e.class_id = p_class_id and e.status = 'active');
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.game_int(jsonb, text, int)', 'public.game_student(uuid)', 'public.game_summary(uuid)', 'public.game_can_link(uuid)',
    'public.game_link_start(text, text, text)', 'public.game_link_poll(text, text)', 'public.game_sync(text, jsonb)', 'public.game_unlink(text)'] loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated'; execute 'grant execute on function ' || f || ' to service_role';
  end loop;
  foreach f in array array['public.game_link_info(text)', 'public.game_link_approve(text, uuid)', 'public.game_device_revoke(uuid)', 'public.game_my_people()', 'public.game_class_board(uuid)'] loop
    execute 'revoke all on function ' || f || ' from public, anon'; execute 'grant execute on function ' || f || ' to authenticated, service_role';
  end loop;
end $$;
