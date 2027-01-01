-- Kiểm thử bảng vàng thử thách tháng (migration 20270101000048). Kết thúc bằng 'ALL_OK' để huỷ dữ liệu thử.
do $$
declare s1 uuid; s2 uuid; s3 uuid; r jsonb; v_m text := 'm' || to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYYY-MM'); v_code text;
begin
  delete from public.game_records where game = 'rg' and rec = v_m;
  insert into public.students (full_name) values ('Ten That Mot') returning id into s1;
  insert into public.students (full_name) values ('Ten That Hai') returning id into s2;
  insert into public.students (full_name, current_level_id) select 'Ten That Ba', id from public.levels where number = 12 returning id into s3;
  insert into public.game_devices (student_id, token_hash, label) values (s1, 'bd-a', 'iPhone'), (s2, 'bd-b', 'iPad');
  insert into public.game_profiles (student_id, nick, level, title, stars) values (s2, 'Sói Bạc', 3, '', 0);
  insert into public.game_records (student_id, game, rec, score, low) values (s1, 'rg', v_m, 55, false), (s2, 'rg', v_m, 81, false), (s3, 'rg', v_m, 99, false), (s1, 'rg', 'm2020-01', 100, false);
  update public.app_settings set value = '"all"' where key = 'sg.visibility';
  r := public.sg_range_board('bd-a');
  if jsonb_array_length(r -> 'rows') <> 2 or r #>> '{rows,0,n}' <> 'Sói Bạc' or (r #>> '{rows,1,v}')::numeric <> 55 or r #>> '{rows,1,me}' <> 'true' or r #> '{rows,1,n}' is not null then raise exception 'FAIL: bảng %', r; end if;
  if r::text like '%Ten That%' or r::text like '%VNC%' then raise exception 'FAIL: lộ tên %', r; end if;
  update public.game_records set score = 5000 where student_id = s2 and rec = v_m;
  if jsonb_array_length(public.sg_range_board('bd-a') -> 'rows') <> 1 then raise exception 'FAIL: điểm lạ'; end if;
  update public.game_records set score = 81 where student_id = s2 and rec = v_m;
  update public.app_settings set value = '"off"' where key = 'sg.visibility';
  if public.sg_range_board('bd-a') is not null then raise exception 'FAIL: tắt mà vẫn ra'; end if;
  update public.app_settings set value = '"beta"' where key = 'sg.visibility';
  select student_code into v_code from public.students where id = s1;
  update public.app_settings set value = jsonb_build_array(v_code) where key = 'sg.beta_codes';
  r := public.sg_range_board('bd-a');
  if jsonb_array_length(r -> 'rows') <> 1 or public.sg_range_board('bd-b') is not null then raise exception 'FAIL: danh sách thử %', r; end if;
  update public.game_devices set revoked_at = now() where token_hash = 'bd-a';
  if public.sg_range_board('bd-a') is not null then raise exception 'FAIL: khoá đã ngắt'; end if;
  if has_function_privilege('anon', 'public.sg_range_board(text)', 'execute') or has_function_privilege('authenticated', 'public.sg_range_board(text)', 'execute') then raise exception 'FAIL: quyền'; end if;
  raise exception 'ALL_OK';
end $$;
