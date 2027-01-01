-- Bài tập Driving Range gửi vào app VN Centre Golf Simulator (spec 40). Chỉ Edge Function game-bridge gọi; máy đã nối mã VNC mới lấy được, và chỉ của đúng hồ sơ đó.
-- null = khoá máy không còn dùng, hoặc Phân tích thành tích chưa mở cho hồ sơ này (sg.visibility).
create or replace function public.sg_plan_data(p_token_hash text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_st uuid; v_mode text; v_codes jsonb; v_level int;
begin
  select public.game_student(d.student_id) into v_st from public.game_devices d where d.token_hash = p_token_hash and d.revoked_at is null;
  if v_st is null then return null; end if;
  select value #>> '{}' into v_mode from public.app_settings where key = 'sg.visibility';
  if v_mode = 'beta' then
    select value into v_codes from public.app_settings where key = 'sg.beta_codes';
    if jsonb_typeof(v_codes) is distinct from 'array' or not exists (
      select 1 from jsonb_array_elements_text(v_codes) c where public.vnc_student_id(c) = v_st) then return null; end if;
  elsif v_mode is distinct from 'all' then
    return null;
  end if;
  begin v_level := public.training_current_level(v_st); exception when others then v_level := null; end;
  return jsonb_build_object(
    'level', v_level,
    'target_hcp', (select target_hcp from public.sg_goals where student_id = v_st),
    'rounds', coalesce((select jsonb_agg(q.holes order by q.played_on, q.created_at) from (
      select r.holes, r.played_on, r.created_at from public.sg_rounds r where r.student_id = v_st and r.deleted_at is null order by r.played_on desc, r.created_at desc limit 10) q), '[]'::jsonb),
    'rows', public.game_range_rows(v_st, 91),
    'today', to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD'));
end $$;
revoke all on function public.sg_plan_data(text) from public, anon, authenticated;
grant execute on function public.sg_plan_data(text) to service_role;
