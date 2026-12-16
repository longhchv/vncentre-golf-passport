-- Ban tổ chức (quản trị, National Tutor, ekip) sửa / thêm / xoá học viên ngay trên trang Ban tổ chức.
-- Xoá là xoá mềm (status = 'cancelled'), khôi phục được; suất miễn phí tự trả lại vì các phép đếm bỏ qua 'cancelled'.
-- Thêm học viên: theo mã VNC (đã có tài khoản) hoặc chỉ nhập thông tin (vd danh sách VGA đã đóng phí):
--   khi đó dòng chưa gắn tài khoản, có claim_token; học viên mở link cá nhân /giao-vien/?c=TOKEN, đăng nhập là tự gắn.

alter table public.cgi_teacher_regs alter column user_id drop not null;
alter table public.cgi_teacher_regs add column if not exists claim_token text unique;
alter table public.cgi_teacher_regs add column if not exists added_by_staff boolean not null default false;

-- Danh sách hồ sơ: trả cả người đã xoá (giao diện để riêng, có nút khôi phục).
create or replace function public.cgi_staff_profiles(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', g.id, 'full_name', g.full_name, 'gender', g.gender, 'birth_year', g.birth_year,
      'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
      'department', g.department, 'homeroom', g.homeroom, 'photo_consent', g.photo_consent,
      'status', g.status, 'foc_code', g.foc_code, 'foc_status', g.foc_status,
      'photo_path', g.photo_path, 'vnc', public.cgi_reg_vnc(g.user_id), 'created_at', g.created_at,
      'linked', g.user_id is not null, 'claim_token', g.claim_token, 'added_by_staff', g.added_by_staff)
      order by g.full_name)
    from public.cgi_teacher_regs g where g.course = p_course), '[]'::jsonb);
end $$;

-- Áp các trường được phép sửa từ p (chỉ trường có trong p). Kiểm tra giống form đăng ký.
create or replace function public._cgi_reg_apply(r public.cgi_teacher_regs, p jsonb)
returns public.cgi_teacher_regs language plpgsql immutable set search_path = public as $$
declare t text;
begin
  if p ? 'full_name' then r.full_name := btrim(p ->> 'full_name'); end if;
  if p ? 'gender' then r.gender := p ->> 'gender'; end if;
  if p ? 'birth_year' then r.birth_year := nullif(p ->> 'birth_year', '')::int; end if;
  if p ? 'phone' then r.phone := btrim(p ->> 'phone'); end if;
  if p ? 'email' then r.email := lower(btrim(p ->> 'email')); end if;
  if p ? 'address' then r.address := btrim(p ->> 'address'); end if;
  if p ? 'school' then r.school := btrim(p ->> 'school'); end if;
  if p ? 'department' then r.department := btrim(p ->> 'department'); end if;
  if p ? 'homeroom' then t := btrim(coalesce(p ->> 'homeroom', '')); r.homeroom := nullif(t, ''); end if;
  if p ? 'photo_consent' then r.photo_consent := (p ->> 'photo_consent')::boolean; end if;
  if r.birth_year is not null and (r.birth_year < 1926 or r.birth_year > 2011) then
    raise exception 'birth_year_invalid' using errcode = '22023'; end if;
  return r;
end $$;

create or replace function public.cgi_staff_reg_update(p_reg uuid, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where id = p_reg for update;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  r := public._cgi_reg_apply(r, coalesce(p, '{}'::jsonb));
  update public.cgi_teacher_regs set full_name = r.full_name, gender = r.gender, birth_year = r.birth_year,
         phone = r.phone, email = r.email, address = r.address, school = r.school, department = r.department,
         homeroom = r.homeroom, photo_consent = r.photo_consent, updated_at = now()
   where id = r.id returning * into r;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.staff_update', 'cgi_teacher_reg', r.id, p);
  return jsonb_build_object('id', r.id);
end $$;

create or replace function public.cgi_staff_reg_cancel(p_reg uuid, p_cancel boolean)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where id = p_reg for update;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  update public.cgi_teacher_regs
     set status = case when p_cancel then 'cancelled' when cert_url is not null then 'certified' else 'registered' end,
         updated_at = now()
   where id = r.id returning * into r;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), case when p_cancel then 'cgi_teacher.staff_cancel' else 'cgi_teacher.staff_restore' end,
          'cgi_teacher_reg', r.id, jsonb_build_object('status', r.status));
  return jsonb_build_object('id', r.id, 'status', r.status);
end $$;

-- Thêm học viên. p_vnc có → gắn tài khoản đó; không có → dòng chờ gắn, trả claim_token để gửi link.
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
  if coalesce(r.full_name, '') = '' or r.gender is null or coalesce(r.phone, '') = '' then
    raise exception 'missing_fields' using errcode = '22023';
  end if;
  r.email := coalesce(nullif(r.email, ''), ph); r.address := coalesce(nullif(r.address, ''), ph);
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
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.staff_add', 'cgi_teacher_reg', r.id, jsonb_build_object('vnc', nullif(v_code, '')));
  return jsonb_build_object('id', r.id, 'claim_token', r.claim_token);
end $$;

-- Học viên mở link cá nhân và đăng nhập: gắn dòng đăng ký vào tài khoản của mình.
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
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.claim', 'cgi_teacher_reg', r.id, '{}'::jsonb);
  return jsonb_build_object('ok', true, 'course', r.course);
end $$;

revoke all on function public._cgi_reg_apply(public.cgi_teacher_regs, jsonb) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['public.cgi_staff_reg_update(uuid, jsonb)', 'public.cgi_staff_reg_cancel(uuid, boolean)',
                           'public.cgi_staff_reg_add(text, text, jsonb)', 'public.cgi_teacher_claim(text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
