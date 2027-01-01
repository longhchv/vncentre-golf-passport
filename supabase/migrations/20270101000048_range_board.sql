-- Bảng vàng thử thách tháng của Driving Range (spec 40). Điểm nằm sẵn ở game_records: game 'rg', rec 'mYYYY-MM', cao nhất mỗi bạn.
-- Chỉ trả biệt danh trong game và điểm của 10 bạn đầu cùng nhóm level. Không trả tên thật, mã VNC; bạn ngoài mười hạng đầu thì không hiện hạng.
-- Theo công tắc sg.visibility: chưa mở cho hồ sơ nào thì hồ sơ đó không xem được và cũng không xuất hiện.
create or replace function public.sg_range_board(p_token_hash text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_st uuid; v_mode text; v_codes jsonb; v_allow uuid[]; v_m text := to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM'); v_lvl int; v_lo int; v_hi int; v_rows jsonb;
begin
  select public.game_student(d.student_id) into v_st from public.game_devices d where d.token_hash = p_token_hash and d.revoked_at is null;
  if v_st is null then return null; end if;
  select value #>> '{}' into v_mode from public.app_settings where key = 'sg.visibility';
  if v_mode = 'beta' then
    select value into v_codes from public.app_settings where key = 'sg.beta_codes';
    if jsonb_typeof(v_codes) is distinct from 'array' then return null; end if;
    select array_agg(public.vnc_student_id(c)) into v_allow from jsonb_array_elements_text(v_codes) c;
    if not (v_st = any(coalesce(v_allow, '{}'))) then return null; end if;
  elsif v_mode is distinct from 'all' then
    return null;
  end if;
  select coalesce(l.number, 0) into v_lvl from public.students s left join public.levels l on l.id = s.current_level_id where s.id = v_st;
  v_lo := case when v_lvl > 15 then 16 when v_lvl > 10 then 11 when v_lvl > 5 then 6 else 0 end;
  v_hi := case when v_lo = 0 then 5 when v_lo = 16 then 999 else v_lo + 4 end;
  with q as (
    select r.student_id, r.score, r.at, nullif(btrim(p.nick), '') as nick, row_number() over (order by r.score desc, r.at, r.student_id) as i
    from public.game_records r
    join public.students s on s.id = r.student_id and s.deleted_at is null and s.merged_into_student_id is null
    left join public.levels l on l.id = s.current_level_id
    left join public.game_profiles p on p.student_id = r.student_id
    where r.game = 'rg' and r.rec = 'm' || v_m and r.score between 0 and 100
      and coalesce(l.number, 0) between v_lo and v_hi and (v_mode = 'all' or r.student_id = any(v_allow)))
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('n', nick, 'v', score, 'me', case when student_id = v_st then true end)) order by i) into v_rows from q where i <= 10;
  return jsonb_build_object('m', v_m, 'g', case when v_lo = 0 then 'level 1 tới 5' when v_lo = 16 then 'level 16 trở lên' else 'level ' || v_lo || ' tới ' || v_hi end, 'rows', coalesce(v_rows, '[]'::jsonb));
end $$;
revoke all on function public.sg_range_board(text) from public, anon, authenticated;
grant execute on function public.sg_range_board(text) to service_role;
