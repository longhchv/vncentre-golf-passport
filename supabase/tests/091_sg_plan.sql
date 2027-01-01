-- Kiểm thử bài tập gửi vào Simulator (migration 20270101000047). Kết thúc bằng 'ALL_OK' để huỷ dữ liệu thử.
do $$
declare s1 uuid; s2 uuid; r jsonb; v_hole jsonb := '{"par":4,"len":340,"pos":[{"lie":"F","d":130}],"onGreen":true,"fp":25,"putts":2}'; v_code text;
begin
  insert into public.students (full_name) values ('Test Plan A') returning id into s1;
  insert into public.students (full_name) values ('Test Plan B') returning id into s2;
  insert into public.game_devices (student_id, token_hash, label) values (s1, 'pl-a', 'iPhone'), (s2, 'pl-b', 'iPad');
  insert into public.sg_rounds (student_id, played_on, holes) select s1, current_date - i, (select jsonb_agg(v_hole) from generate_series(1, 9)) from generate_series(1, 12) i;
  insert into public.sg_goals (student_id, target_hcp) values (s1, 12);
  perform public.game_range_sync('pl-a', jsonb_build_array(jsonb_build_object('d', current_date, 'src', 'mevo', 'b', 'golf', 'c', 'i7', 'tg', 0, 'n', 5, 'ca', 118)), false);

  update public.app_settings set value = '"all"' where key = 'sg.visibility';
  r := public.sg_plan_data('pl-a');
  if jsonb_array_length(r -> 'rounds') <> 10 or jsonb_array_length(r #> '{rounds,0}') <> 9 or (r ->> 'target_hcp')::numeric <> 12 or r #>> '{rows,0,c}' <> 'i7' or r ->> 'today' !~ '^\d{4}-\d\d-\d\d$' then raise exception 'FAIL: dữ liệu %', r; end if;
  r := public.sg_plan_data('pl-b');
  if r -> 'rounds' <> '[]'::jsonb or r -> 'rows' <> '[]'::jsonb then raise exception 'FAIL: lẫn hồ sơ %', r; end if;

  update public.app_settings set value = '"off"' where key = 'sg.visibility';
  if public.sg_plan_data('pl-a') is not null then raise exception 'FAIL: tắt mà vẫn ra'; end if;
  update public.app_settings set value = '"beta"' where key = 'sg.visibility';
  update public.app_settings set value = '[]' where key = 'sg.beta_codes';
  if public.sg_plan_data('pl-a') is not null then raise exception 'FAIL: ngoài danh sách thử mà vẫn ra'; end if;
  select student_code into v_code from public.students where id = s1;
  if public.vnc_student_id(v_code) = s1 then
    update public.app_settings set value = jsonb_build_array(v_code) where key = 'sg.beta_codes';
    if public.sg_plan_data('pl-a') is null or public.sg_plan_data('pl-b') is not null then raise exception 'FAIL: danh sách thử'; end if;
  else raise exception 'FAIL: mã thử %', v_code; end if;

  update public.game_devices set revoked_at = now() where token_hash = 'pl-a';
  if public.sg_plan_data('pl-a') is not null or public.sg_plan_data('khong-co') is not null then raise exception 'FAIL: khoá đã ngắt'; end if;
  if has_function_privilege('anon', 'public.sg_plan_data(text)', 'execute') or has_function_privilege('authenticated', 'public.sg_plan_data(text)', 'execute') then raise exception 'FAIL: quyền'; end if;
  raise exception 'ALL_OK';
end $$;
