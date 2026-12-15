-- Khoá CGI: điểm danh 4 ca (sáng/chiều × 2 ngày) bằng quét mã QR của học viên, theo dõi chuyên cần, Tutor chấm điểm.
--   Người quét / chấm: quản trị VN Centre hoặc National Tutor (cgi_is_tutor). Mã QR học viên chứa mã VNC
--   (đường dẫn cgi.vncentre.net/giao-vien/?vnc=…), không phải mã đăng nhập.

create table if not exists public.cgi_attendance (
  id         uuid primary key default gen_random_uuid(),
  course     text not null,
  reg_id     uuid not null references public.cgi_teacher_regs (id) on delete cascade,
  session    text not null check (session in ('d1am', 'd1pm', 'd2am', 'd2pm')),
  scanned_at timestamptz not null default now(),
  scanned_by uuid,
  unique (reg_id, session)
);
create index if not exists cgi_attendance_course on public.cgi_attendance (course, session);

create table if not exists public.cgi_scores (
  reg_id     uuid primary key references public.cgi_teacher_regs (id) on delete cascade,
  course     text not null,
  score      int check (score between 0 and 10),
  result     text check (result in ('pass', 'support')),
  note       text not null default '' check (char_length(note) <= 2000),
  updated_by text,
  updated_at timestamptz not null default now()
);

alter table public.cgi_attendance enable row level security;
alter table public.cgi_scores enable row level security;
revoke all on public.cgi_attendance from anon, authenticated;
revoke all on public.cgi_scores from anon, authenticated;

create or replace function public.cgi_is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin() or public.cgi_is_tutor();
$$;

create or replace function public.cgi_reg_vnc(p_user uuid)
returns text language sql stable security definer set search_path = public as $$
  select s.student_code from public.student_guardians sg join public.guardians gu on gu.id = sg.guardian_id
    join public.students s on s.id = sg.student_id
   where gu.user_id = p_user and sg.relationship = 'self' and sg.deleted_at is null limit 1;
$$;

-- Quét: p_code là mã VNC hoặc cả đường dẫn trong QR. Trả về tên, trường, đã quét ca này chưa.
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
  insert into public.cgi_attendance (course, reg_id, session, scanned_by) values (p_course, r.id, p_session, auth.uid())
  on conflict (reg_id, session) do nothing returning * into a;
  if a.id is not null then v_new := true; else select * into a from public.cgi_attendance where reg_id = r.id and session = p_session; end if;
  return jsonb_build_object('reg_id', r.id, 'full_name', r.full_name, 'school', r.school, 'vnc', v_code, 'photo_path', r.photo_path,
    'new', v_new, 'scanned_at', a.scanned_at,
    'sessions', (select coalesce(jsonb_agg(x.session), '[]'::jsonb) from public.cgi_attendance x where x.reg_id = r.id));
end $$;

create or replace function public.cgi_staff_uncheck(p_reg uuid, p_session text)
returns boolean language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.cgi_attendance where reg_id = p_reg and session = p_session;
  return found;
end $$;

-- Danh sách lớp: chuyên cần 4 ca + điểm.
create or replace function public.cgi_staff_roster(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'start_date', (select start_date from public.cgi_prep_courses where course = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('reg_id', g.id, 'full_name', g.full_name, 'school', g.school,
        'vnc', public.cgi_reg_vnc(g.user_id), 'photo_path', g.photo_path,
        'att', (select coalesce(jsonb_object_agg(a.session, a.scanned_at), '{}'::jsonb) from public.cgi_attendance a where a.reg_id = g.id),
        'score', s.score, 'result', s.result, 'note', s.note, 'scored_by', s.updated_by) order by g.full_name)
      from public.cgi_teacher_regs g left join public.cgi_scores s on s.reg_id = g.id
     where g.course = p_course and g.status <> 'cancelled'), '[]'::jsonb));
end $$;

create or replace function public.cgi_staff_score(p_reg uuid, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; s public.cgi_scores;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where id = p_reg;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into public.cgi_scores (reg_id, course, score, result, note, updated_by)
  values (r.id, r.course, nullif(p ->> 'score', '')::int, nullif(p ->> 'result', ''), coalesce(p ->> 'note', ''), public.cgi_tutor_name())
  on conflict (reg_id) do update set
    score  = case when p ? 'score' then nullif(p ->> 'score', '')::int else cgi_scores.score end,
    result = case when p ? 'result' then nullif(p ->> 'result', '') else cgi_scores.result end,
    note   = case when p ? 'note' then coalesce(p ->> 'note', '') else cgi_scores.note end,
    updated_by = public.cgi_tutor_name(), updated_at = now()
  returning * into s;
  return to_jsonb(s);
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.cgi_is_staff()', 'public.cgi_reg_vnc(uuid)', 'public.cgi_staff_checkin(text, text, text)',
                           'public.cgi_staff_uncheck(uuid, text)', 'public.cgi_staff_roster(text)', 'public.cgi_staff_score(uuid, jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
