-- Game gợi ý khoảng cách vừa sức theo tuổi và cấp độ (spec 40).
-- Chỉ gửi số tuổi tròn (4 tới 19, 19 là người lớn) và số cấp độ cho máy đã được phụ huynh nối; không gửi ngày sinh.

create or replace function public.game_age(p_student uuid)
returns int language sql stable security definer set search_path = public as $$
  select greatest(4, least(19, extract(year from age(current_date, coalesce(s.date_of_birth, make_date(s.birth_year, 7, 1))))::int))
  from public.students s where s.id = p_student and coalesce(s.date_of_birth, make_date(s.birth_year, 7, 1)) is not null
$$;
revoke all on function public.game_age(uuid) from public, anon, authenticated;

-- Giữ nguyên thân hàm của bản 42, chỉ thêm hai trường age và lvl ở kết quả.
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
    'age', public.game_age(v_st),
    'lvl', (select l.number from public.students s2 join public.levels l on l.id = s2.current_level_id where s2.id = v_st),
    'records', coalesce((select jsonb_agg(jsonb_build_object('g', game, 'k', rec, 'v', score, 'low', low)) from public.game_records where student_id = v_st), '[]'::jsonb));
end $$;
