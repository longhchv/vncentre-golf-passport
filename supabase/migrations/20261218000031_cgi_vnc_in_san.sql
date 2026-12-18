-- VNC in sẵn cho học viên ban tổ chức thêm (vd danh sách VGA chưa có tài khoản):
-- tạo hồ sơ golfer chờ nhận (students, mã VNC tự sinh), gắn vào đăng ký. Quét mã này để điểm danh được ngay.
-- Khi học viên mở link và đăng nhập: nếu tài khoản chưa có hồ sơ golfer, hồ sơ chờ nhận thành hồ sơ của họ (giữ đúng mã in trên thẻ).
alter table public.cgi_teacher_regs add column if not exists pre_student_id uuid references public.students(id);

create or replace function public._cgi_ensure_pre_student(p_reg uuid)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; v uuid;
begin
  select * into r from public.cgi_teacher_regs where id = p_reg for update;
  if r.id is null or r.user_id is not null then return null; end if;
  if r.pre_student_id is not null then return r.pre_student_id; end if;
  insert into public.students (full_name, verification_status, self_reported)
  values (r.full_name, 'pending_review', jsonb_build_object('source', 'cgi_pre', 'reg_id', r.id, 'course', r.course))
  returning id into v;
  update public.cgi_teacher_regs set pre_student_id = v where id = r.id;
  return v;
end $$;
revoke all on function public._cgi_ensure_pre_student(uuid) from public, anon, authenticated;

-- Mã VNC của một đăng ký: mã tài khoản nếu đã nhận, không thì mã in sẵn.
create or replace function public.cgi_reg_code(p_reg uuid)
returns text language sql stable security definer set search_path = public as $$
  select coalesce(public.cgi_reg_vnc(g.user_id), (select s.student_code from public.students s where s.id = g.pre_student_id))
    from public.cgi_teacher_regs g where g.id = p_reg;
$$;
revoke all on function public.cgi_reg_code(uuid) from public, anon;
grant execute on function public.cgi_reg_code(uuid) to authenticated;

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
   where g.course = p_course and g.status <> 'cancelled' and upper(public.cgi_reg_code(g.id)) = v_code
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
   where g.course = p_course and g.status <> 'cancelled' and upper(public.cgi_reg_code(g.id)) = v_code
   order by g.created_at desc limit 1;
  if r.id is null then raise exception 'not_in_course' using errcode = 'P0002'; end if;
  insert into public.cgi_attendance (course, reg_id, session, scanned_at, scanned_by, left_at)
  values (p_course, r.id, p_session, null, auth.uid(), now())
  on conflict (reg_id, session) do update set left_at = now()
  returning * into a;
  return jsonb_build_object('reg_id', r.id, 'full_name', r.full_name, 'school', r.school, 'vnc', v_code,
    'scanned_at', a.scanned_at, 'left_at', a.left_at);
end $$;

create or replace function public.cgi_staff_roster(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'start_date', (select start_date from public.cgi_prep_courses where course = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('reg_id', g.id, 'full_name', g.full_name, 'school', g.school,
        'vnc', public.cgi_reg_code(g.id), 'photo_path', g.photo_path,
        'att', (select coalesce(jsonb_object_agg(a.session, a.scanned_at), '{}'::jsonb) from public.cgi_attendance a where a.reg_id = g.id and a.scanned_at is not null),
        'left', (select coalesce(jsonb_object_agg(a.session, a.left_at), '{}'::jsonb) from public.cgi_attendance a where a.reg_id = g.id and a.left_at is not null),
        'score', s.score, 'result', s.result, 'note', s.note, 'scored_by', s.updated_by) order by g.full_name)
      from public.cgi_teacher_regs g left join public.cgi_scores s on s.reg_id = g.id
     where g.course = p_course and g.status <> 'cancelled'), '[]'::jsonb));
end $$;

create or replace function public.cgi_staff_profiles(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', g.id, 'full_name', g.full_name, 'gender', g.gender, 'birth_year', g.birth_year,
      'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
      'department', g.department, 'homeroom', g.homeroom, 'photo_consent', g.photo_consent,
      'status', g.status, 'foc_code', g.foc_code, 'foc_status', g.foc_status,
      'photo_path', g.photo_path, 'vnc', public.cgi_reg_code(g.id), 'created_at', g.created_at,
      'linked', g.user_id is not null, 'claim_token', g.claim_token, 'added_by_staff', g.added_by_staff)
      order by g.full_name)
    from public.cgi_teacher_regs g where g.course = p_course), '[]'::jsonb);
end $$;

create or replace function public.cgi_staff_reg_add(p_course text, p_vnc text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_code text; v_user uuid; r public.cgi_teacher_regs; ph constant text := '(chưa cập nhật)';
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  v_code := upper(btrim(coalesce(p_vnc, '')));
  if v_code ~ '^[0-9]+$' then v_code := 'VNC-' || lpad(v_code, 6, '0'); end if;
  if v_code <> '' then
    select gu.user_id into v_user from public.students s
      join public.student_guardians sg on sg.student_id = s.id and sg.relationship = 'self' and sg.deleted_at is null
      join public.guardians gu on gu.id = sg.guardian_id
     where upper(s.student_code) = v_code and gu.user_id is not null limit 1;
    if v_user is null then raise exception 'vnc_not_found' using errcode = 'P0002'; end if;
    select * into r from public.cgi_teacher_regs where user_id = v_user and course = p_course for update;
    if r.id is not null and r.status <> 'cancelled' then raise exception 'already_registered' using errcode = '23505'; end if;
  end if;
  if r.id is null then r.user_id := v_user; r.course := p_course; r.photo_consent := false; end if;
  r := public._cgi_reg_apply(r, coalesce(p, '{}'::jsonb));
  if coalesce(r.full_name, '') = '' or r.gender is null then
    raise exception 'missing_fields' using errcode = '22023';
  end if;
  r.email := coalesce(nullif(r.email, ''), ph); r.phone := coalesce(nullif(r.phone, ''), ph); r.address := coalesce(nullif(r.address, ''), ph);
  r.school := coalesce(nullif(r.school, ''), ph); r.department := coalesce(nullif(r.department, ''), ph);
  if r.id is null then
    insert into public.cgi_teacher_regs (user_id, course, full_name, gender, birth_year, phone, email, address, school,
           department, homeroom, photo_consent, status, added_by_staff, claim_token)
    values (r.user_id, r.course, r.full_name, r.gender, r.birth_year, r.phone, r.email, r.address, r.school,
           r.department, r.homeroom, coalesce(r.photo_consent, false), 'registered', true,
           case when r.user_id is null then substr(md5(random()::text || clock_timestamp()::text), 1, 12) end)
    returning * into r;
  else
    update public.cgi_teacher_regs set full_name = r.full_name, gender = r.gender, birth_year = r.birth_year,
           phone = r.phone, email = r.email, address = r.address, school = r.school, department = r.department,
           homeroom = r.homeroom, photo_consent = r.photo_consent,
           status = case when cert_url is not null then 'certified' else 'registered' end, updated_at = now()
     where id = r.id returning * into r;
  end if;
  if r.user_id is null then perform public._cgi_ensure_pre_student(r.id); end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.staff_add', 'cgi_teacher_reg', r.id, jsonb_build_object('vnc', nullif(v_code, '')));
  return jsonb_build_object('id', r.id, 'claim_token', r.claim_token, 'vnc', public.cgi_reg_code(r.id));
end $$;

create or replace function public.cgi_teacher_claim(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where claim_token = btrim(coalesce(p_token, '')) for update;
  if r.id is null then
    if exists (select 1 from public.cgi_teacher_regs where user_id = auth.uid() and status <> 'cancelled') then
      return jsonb_build_object('ok', true, 'already', true); end if;
    raise exception 'claim_invalid' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.cgi_teacher_regs where user_id = auth.uid() and course = r.course and id <> r.id and status <> 'cancelled') then
    raise exception 'already_registered' using errcode = '23505';
  end if;
  delete from public.cgi_teacher_regs where user_id = auth.uid() and course = r.course and id <> r.id and status = 'cancelled';
  update public.cgi_teacher_regs set user_id = auth.uid(), claim_token = null, updated_at = now() where id = r.id returning * into r;
  if r.pre_student_id is not null and public.auth_self_student() is null then
    declare v_g uuid; begin
      v_g := public.ensure_my_guardian();
      insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
      values (r.pre_student_id, v_g, 'self', true, true, 'cgi_claim', 'active', now()) on conflict do nothing;
      update public.students set verification_status = 'verified', updated_at = now() where id = r.pre_student_id;
    exception when others then null; end;
  end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.claim', 'cgi_teacher_reg', r.id, '{}'::jsonb);
  return jsonb_build_object('ok', true, 'course', r.course);
end $$;

-- Cấp mã in sẵn cho các đăng ký chưa nhận tài khoản hiện có.
do $$ declare x uuid; begin
  for x in select id from public.cgi_teacher_regs where user_id is null and pre_student_id is null and status <> 'cancelled' loop
    perform public._cgi_ensure_pre_student(x);
  end loop;
end $$;
