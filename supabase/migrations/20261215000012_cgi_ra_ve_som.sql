-- Điểm danh CGI: chế độ "Ra về" — chỉ quét khi học viên về sớm; ghi giờ về cho ca đó.
alter table public.cgi_attendance add column if not exists left_at timestamptz;
alter table public.cgi_attendance alter column scanned_at drop not null;

create or replace function public.cgi_staff_checkout(p_course text, p_session text, p_code text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_code text; r public.cgi_teacher_regs; a public.cgi_attendance;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_session not in ('d1am', 'd1pm', 'd2am', 'd2pm') then raise exception 'session_invalid' using errcode = '22023'; end if;
  v_code := upper(coalesce(substring(coalesce(p_code, '') from '(?i)vnc[-=]?([0-9]{3,})'), ''));
  if v_code = '' and coalesce(p_code, '') ~ '^\s*[0-9]{3,}\s*$' then v_code := btrim(p_code); end if;
  if v_code = '' then raise exception 'code_invalid' using errcode = '22023'; end if;
  v_code := 'VNC-' || lpad(ltrim(v_code, '0'), 6, '0');
  select g.* into r from public.cgi_teacher_regs g
   where g.course = p_course and g.status <> 'cancelled' and upper(public.cgi_reg_vnc(g.user_id)) = v_code
   order by g.created_at desc limit 1;
  if r.id is null then raise exception 'not_in_course' using errcode = 'P0002'; end if;
  insert into public.cgi_attendance (course, reg_id, session, scanned_at, scanned_by, left_at)
  values (p_course, r.id, p_session, null, auth.uid(), now())
  on conflict (reg_id, session) do update set left_at = now()
  returning * into a;
  return jsonb_build_object('reg_id', r.id, 'full_name', r.full_name, 'school', r.school, 'vnc', v_code,
    'scanned_at', a.scanned_at, 'left_at', a.left_at);
end $$;

-- Quét vào: nếu trước đó chỉ có giờ về (quét nhầm thứ tự) thì ghi thêm giờ vào
create or replace function public.cgi_staff_checkin(p_course text, p_session text, p_code text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_code text; r public.cgi_teacher_regs; a public.cgi_attendance; v_new boolean := false;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_session not in ('d1am', 'd1pm', 'd2am', 'd2pm') then raise exception 'session_invalid' using errcode = '22023'; end if;
  v_code := upper(coalesce(substring(coalesce(p_code, '') from '(?i)vnc[-=]?([0-9]{3,})'), ''));
  if v_code = '' and coalesce(p_code, '') ~ '^\s*[0-9]{3,}\s*$' then v_code := btrim(p_code); end if;
  if v_code = '' then raise exception 'code_invalid' using errcode = '22023'; end if;
  v_code := 'VNC-' || lpad(ltrim(v_code, '0'), 6, '0');
  select g.* into r from public.cgi_teacher_regs g
   where g.course = p_course and g.status <> 'cancelled' and upper(public.cgi_reg_vnc(g.user_id)) = v_code
   order by g.created_at desc limit 1;
  if r.id is null then raise exception 'not_in_course' using errcode = 'P0002'; end if;
  select * into a from public.cgi_attendance where reg_id = r.id and session = p_session;
  if a.id is null then
    insert into public.cgi_attendance (course, reg_id, session, scanned_by) values (p_course, r.id, p_session, auth.uid())
    on conflict (reg_id, session) do nothing returning * into a;
    v_new := a.id is not null;
    if not v_new then select * into a from public.cgi_attendance where reg_id = r.id and session = p_session; end if;
  elsif a.scanned_at is null then
    update public.cgi_attendance set scanned_at = now(), scanned_by = auth.uid() where id = a.id returning * into a;
    v_new := true;
  end if;
  return jsonb_build_object('reg_id', r.id, 'full_name', r.full_name, 'school', r.school, 'vnc', v_code, 'photo_path', r.photo_path,
    'new', v_new, 'scanned_at', a.scanned_at,
    'left_at', a.left_at,
    'sessions', (select coalesce(jsonb_agg(x.session), '[]'::jsonb) from public.cgi_attendance x where x.reg_id = r.id and x.scanned_at is not null));
end $$;

-- Bỏ ghi "về sớm" (quét nhầm)
create or replace function public.cgi_staff_clear_leave(p_reg uuid, p_session text)
returns boolean language plpgsql volatile security definer set search_path = public as $$
declare n int;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.cgi_attendance set left_at = null where reg_id = p_reg and session = p_session;
  get diagnostics n = row_count;
  delete from public.cgi_attendance where reg_id = p_reg and session = p_session and scanned_at is null and left_at is null;
  return n > 0;
end $$;

-- Danh sách: thêm giờ về sớm theo ca (att chỉ tính ca có giờ vào)
create or replace function public.cgi_staff_roster(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'start_date', (select start_date from public.cgi_prep_courses where course = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('reg_id', g.id, 'full_name', g.full_name, 'school', g.school,
        'vnc', public.cgi_reg_vnc(g.user_id), 'photo_path', g.photo_path,
        'att', (select coalesce(jsonb_object_agg(a.session, a.scanned_at), '{}'::jsonb) from public.cgi_attendance a where a.reg_id = g.id and a.scanned_at is not null),
        'left', (select coalesce(jsonb_object_agg(a.session, a.left_at), '{}'::jsonb) from public.cgi_attendance a where a.reg_id = g.id and a.left_at is not null),
        'score', s.score, 'result', s.result, 'note', s.note, 'scored_by', s.updated_by) order by g.full_name)
      from public.cgi_teacher_regs g left join public.cgi_scores s on s.reg_id = g.id
     where g.course = p_course and g.status <> 'cancelled'), '[]'::jsonb));
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.cgi_staff_checkout(text, text, text)', 'public.cgi_staff_clear_leave(uuid, text)', 'public.cgi_staff_roster(text)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
