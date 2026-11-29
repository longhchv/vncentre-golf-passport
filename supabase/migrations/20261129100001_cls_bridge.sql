-- Cổng nối web "Lãnh sự – Hành trình ký ức" (cls.vncentre.net) ↔ Golf Passport: cấp mã VNC cho người lớn
-- được lập hồ sơ nhân vật (cán bộ, hưu trí Cục Lãnh sự). Spec 28.
-- Máy chủ gọi máy chủ qua Edge Function cls-bridge (khoá CLS_API_KEY); hàm SQL chỉ service_role gọi được.
-- Cách ghép giống crew_import (spec 11): theo SĐT / email; cùng liên hệ khác tên hoặc cùng tên khác liên hệ → chờ chọn, không tự gộp.

create table if not exists public.cls_issue_log (
  cls_person_id text primary key,            -- id hồ sơ nhân vật bên web Lãnh sự (uuid dạng chữ)
  student_id uuid not null references public.students(id),
  guardian_id uuid references public.guardians(id),
  action text not null,                       -- new_self | new_self_account | reuse
  full_name text,
  contact text,
  created_at timestamptz not null default now()
);
alter table public.cls_issue_log enable row level security;
drop policy if exists cls_issue_log_admin on public.cls_issue_log;
create policy cls_issue_log_admin on public.cls_issue_log for select using (public.is_admin());

-- p: { cls_person_id, full_name, contact, birth_year?, decision?: 'auto' | 'new' | '<student_id>' }
-- Trả về: { result: 'ok', action, student_id, student_code } | { result: 'suspect', reason, candidates: [...] } | { result: 'error', error }
create or replace function public.cls_issue_person(p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_ref text := btrim(coalesce(p ->> 'cls_person_id', ''));
  v_name text := regexp_replace(btrim(coalesce(p ->> 'full_name', '')), '\s+', ' ', 'g');
  v_contact jsonb := public.crew_parse_contact(p ->> 'contact');
  v_decision text := coalesce(nullif(p ->> 'decision', ''), 'auto');
  v_year int;
  v_log public.cls_issue_log;
  v_guardian uuid;
  v_user uuid;
  v_student uuid;
  v_action text;
  v_candidates jsonb;
begin
  if v_ref = '' or length(v_ref) > 64 then return jsonb_build_object('result', 'error', 'error', 'ref_required'); end if;
  if v_name = '' then return jsonb_build_object('result', 'error', 'error', 'name_required'); end if;
  if v_contact ->> 'kind' in ('none', 'invalid') then
    return jsonb_build_object('result', 'error', 'error', 'contact_' || (v_contact ->> 'kind'));
  end if;
  begin
    v_year := nullif(btrim(coalesce(p ->> 'birth_year', '')), '')::int;
  exception when others then v_year := null;
  end;
  if v_year is not null and (v_year < 1900 or v_year > extract(year from now())::int - 11) then v_year := null; end if;

  -- Đã cấp trước đó cho hồ sơ này: trả lại mã cũ (gọi lại không tạo trùng)
  select * into v_log from public.cls_issue_log where cls_person_id = v_ref;
  if v_log.student_id is not null then
    return jsonb_build_object('result', 'ok', 'action', 'already', 'student_id', v_log.student_id,
      'student_code', (select student_code from public.students where id = v_log.student_id));
  end if;

  perform set_config('app.audit_reason', 'Cấp mã VNC từ web Lãnh sự – Hành trình ký ức', true);

  -- Tìm người đã có theo liên hệ: người giám hộ (ưu tiên có tài khoản), rồi tài khoản (profiles)
  if v_contact ->> 'kind' = 'phone' then
    select g.id, g.user_id into v_guardian, v_user from public.guardians g
    where g.phone = v_contact ->> 'value' and g.deleted_at is null order by (g.user_id is null), g.created_at limit 1;
    if v_guardian is null then select pr.user_id into v_user from public.profiles pr where pr.phone = v_contact ->> 'value' limit 1; end if;
  else
    select g.id, g.user_id into v_guardian, v_user from public.guardians g
    where lower(g.email) = v_contact ->> 'value' and g.deleted_at is null order by (g.user_id is null), g.created_at limit 1;
    if v_guardian is null then select pr.user_id into v_user from public.profiles pr where lower(pr.email) = v_contact ->> 'value' limit 1; end if;
  end if;
  if v_guardian is null and v_user is not null then
    select g.id into v_guardian from public.guardians g where g.user_id = v_user and g.deleted_at is null limit 1;
  end if;

  if v_decision not in ('auto', 'new') then
    select id into v_student from public.students where id = v_decision::uuid and deleted_at is null and merged_into_student_id is null;
    if v_student is null then return jsonb_build_object('result', 'error', 'error', 'student_not_found'); end if;
    v_action := 'reuse';
  else
    -- Hồ sơ tự chơi ('self') gắn với liên hệ này
    if v_guardian is not null then
      select s.id into v_student from public.student_guardians sg join public.students s on s.id = sg.student_id
      where sg.guardian_id = v_guardian and sg.relationship = 'self' and sg.deleted_at is null
        and s.deleted_at is null and s.merged_into_student_id is null
      order by sg.created_at limit 1;
      if v_student is not null and v_decision = 'auto'
         and public.normalize_name((select full_name from public.students where id = v_student)) <> public.normalize_name(v_name) then
        return jsonb_build_object('result', 'suspect', 'reason', 'contact_other_name', 'candidates',
          (select jsonb_agg(jsonb_build_object('student_id', s.id, 'student_code', s.student_code, 'full_name', s.full_name))
           from public.students s where s.id = v_student));
      end if;
      if v_decision = 'new' then v_student := null; end if;
    end if;
    -- Tạo mới mà đã có người cùng tên (khác liên hệ): chờ chọn
    if v_student is null and v_decision = 'auto' then
      select jsonb_agg(jsonb_build_object('student_id', s.id, 'student_code', s.student_code, 'full_name', s.full_name)) into v_candidates
      from public.students s where s.deleted_at is null and s.merged_into_student_id is null
        and public.normalize_name(s.full_name) = public.normalize_name(v_name);
      if v_candidates is not null then
        return jsonb_build_object('result', 'suspect', 'reason', 'same_name_other_contact', 'candidates', v_candidates);
      end if;
    end if;
    v_action := case when v_student is not null then 'reuse' when v_guardian is not null or v_user is not null then 'new_self_account' else 'new_self' end;
  end if;

  if v_student is null then
    if v_guardian is null then
      insert into public.guardians (user_id, full_name, phone, email)
      values (v_user, v_name,
              case when v_contact ->> 'kind' = 'phone' then v_contact ->> 'value' end,
              case when v_contact ->> 'kind' = 'email' then v_contact ->> 'value' end)
      returning id into v_guardian;
    end if;
    insert into public.students (full_name, birth_year, verification_status, self_reported)
    values (v_name, v_year, 'verified', jsonb_build_object('source', 'cls', 'cls_person_id', v_ref, 'submitted_at', now()))
    returning id into v_student;
    insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
    values (v_student, v_guardian, 'self', true, true, 'admin', 'active', now());
  end if;

  insert into public.cls_issue_log (cls_person_id, student_id, guardian_id, action, full_name, contact)
  values (v_ref, v_student, v_guardian, v_action, v_name, v_contact ->> 'value');

  return jsonb_build_object('result', 'ok', 'action', v_action, 'student_id', v_student,
    'student_code', (select student_code from public.students where id = v_student));
end $$;

revoke execute on function public.cls_issue_person(jsonb) from public, anon, authenticated;
grant execute on function public.cls_issue_person(jsonb) to service_role;

-------------------------------------------------------------------------------
-- Nhận hồ sơ lập sẵn khi đăng nhập lần đầu (auth_onboard). Giữ nguyên thân hàm của
-- 20261127000090_auth_onboarding.sql, chỉ thêm khối "Spec 33" và cờ claimed trong kết quả.
-------------------------------------------------------------------------------
create or replace function public.auth_onboard(p_full_name text, p_birth_year int, p_kind text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_name text := regexp_replace(btrim(coalesce(p_full_name, '')), '\s+', ' ', 'g');
  v_year int := extract(year from now())::int;
  v_student uuid;
  v_guardian uuid;
  v_created boolean := false;
  v_claimed boolean := false;
begin
  if auth.uid() is null or not exists (select 1 from public.profiles where user_id = auth.uid()) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if exists (select 1 from public.student_accounts where user_id = auth.uid()) then
    raise exception 'student_account' using errcode = '42501';
  end if;
  if char_length(v_name) < 2 or char_length(v_name) > 100 then raise exception 'name_required' using errcode = '22023'; end if;
  if p_birth_year is null or p_birth_year < v_year - 100 or p_birth_year > v_year then raise exception 'birth_year_invalid' using errcode = '22023'; end if;
  if p_kind not in ('student', 'adult') then raise exception 'kind_invalid' using errcode = '22023'; end if;

  -- Một tài khoản một lúc: hai lần bấm / hai thiết bị cùng lúc không tạo hai hồ sơ
  perform pg_advisory_xact_lock(hashtext('auth_onboard:' || auth.uid()::text));
  perform set_config('app.auth_onboarding', 'on', true);
  update public.profiles set full_name = v_name, birth_year = p_birth_year, account_kind = p_kind,
         onboarded_at = coalesce(onboarded_at, now())
  where user_id = auth.uid();
  perform set_config('app.auth_onboarding', 'off', true);

  v_student := public.auth_self_student();
  -- Spec 33: hồ sơ người lớn lập sẵn theo liên hệ (cls-bridge, crew_import) — tài khoản mới có cùng SĐT / email
  -- (đã xác thực qua Supabase Auth) và chưa có dòng người giám hộ → nhận hồ sơ đó, giữ nguyên mã VNC, không tạo mã mới.
  if v_student is null and public.my_guardian_id() is null then
    select g.id, sg.student_id into v_guardian, v_student
    -- Chỉ tin liên hệ Supabase Auth đã xác nhận: dự án cho đăng ký bằng email chưa xác nhận mà vẫn vào bước Chào mừng
    from public.profiles pr
    join auth.users au on au.id = pr.user_id
    join public.guardians g on g.user_id is null and g.deleted_at is null
      and ((pr.phone is not null and au.phone_confirmed_at is not null and g.phone = pr.phone)
           or (pr.email is not null and au.email_confirmed_at is not null and lower(g.email) = lower(pr.email)))
    join public.student_guardians sg on sg.guardian_id = g.id and sg.relationship = 'self' and sg.deleted_at is null
    join public.students s on s.id = sg.student_id and s.deleted_at is null and s.merged_into_student_id is null
    where pr.user_id = auth.uid()
    order by sg.created_at
    limit 1;
    if v_student is not null then
      update public.guardians set user_id = auth.uid(), full_name = coalesce(full_name, v_name) where id = v_guardian;
      update public.students set birth_year = coalesce(birth_year, p_birth_year) where id = v_student;
      v_claimed := true;
    end if;
  end if;
  if v_student is null then
    v_guardian := public.ensure_my_guardian();
    update public.guardians set full_name = coalesce(full_name, v_name) where id = v_guardian;
    insert into public.students (full_name, birth_year, verification_status, self_reported)
    values (v_name, p_birth_year, 'pending_review',
            jsonb_build_object('source', 'onboarding', 'submitted_at', now(), 'full_name', v_name,
                               'birth_year', p_birth_year, 'kind', p_kind))
    returning id into v_student;
    insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
    values (v_student, v_guardian, 'self', true, true, 'onboarding', 'active', now());
    v_created := true;
  else
    -- Hồ sơ self đã có: chỉ bổ sung năm sinh nếu còn trống, không đổi tên / mã
    update public.students set birth_year = coalesce(birth_year, p_birth_year) where id = v_student;
  end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'auth.onboard', 'student', v_student, jsonb_build_object('created', v_created, 'claimed', v_claimed, 'kind', p_kind));
  return jsonb_build_object('student_id', v_student, 'created', v_created, 'claimed', v_claimed,
    'student_code', (select student_code from public.students where id = v_student));
end $$;
