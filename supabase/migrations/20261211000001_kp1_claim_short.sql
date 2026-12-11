-- Spec 37 · KP1, KP2, KP4 — kích hoạt rút gọn bằng mã trên phiếu (/c/<mã>), đồng ý ảnh buổi học, in phiếu.
-- Chỉ thay thân hàm và mở rộng ràng buộc; không đổi dữ liệu đã có.
--   · KP-R2: với mã kích hoạt, câu hỏi xác minh luôn là ngày sinh của con (bỏ nhánh hỏi họ tên).
--   · KP-R3: hồ sơ chưa có ngày sinh thì không kích hoạt được bằng mã (báo liên hệ HLV).
--   · KP2: thêm loại đồng ý 'class_photo' (ảnh buổi học gửi riêng cho gia đình), luôn hỏi khi kích hoạt bằng mã.
--   · KP1 màn 3: nhận họ tên và SĐT phụ huynh (chưa xác thực) trong p_data, chỉ điền khi người giám hộ còn trống.
--   · KP4: HLV lớp (coach / head_coach) cũng lấy được danh sách mã để in phiếu; trả thêm has_dob.

-------------------------------------------------------------------------------
-- KP2 · Loại đồng ý mới
-------------------------------------------------------------------------------
alter table public.consents drop constraint if exists consents_type_check;
alter table public.consents add constraint consents_type_check
  check (type in ('terms', 'privacy', 'leaderboard_name', 'photo', 'contact_by_vncentre', 'class_photo'));

-------------------------------------------------------------------------------
-- Tra mã trên phiếu: thêm has_dob để màn 1 báo sớm "chưa đủ thông tin" (KP-R3)
-------------------------------------------------------------------------------
create or replace function public.claim_lookup(p_code text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_code text := public.normalize_code(p_code);
  v_ip text := public.client_ip();
  v_fail int;
  s record;
begin
  if v_ip is not null then
    select count(*) into v_fail from public.code_attempts
    where kind in ('passport_lookup', 'claim_lookup') and ip = v_ip and not success
      and created_at > now() - make_interval(mins => public.setting_int('code_entry.lock_minutes', 60));
    if v_fail >= public.setting_int('code_entry.max_failures_per_ip_per_hour', 10) then
      return jsonb_build_object('result', 'locked', 'retry_minutes', public.setting_int('code_entry.lock_minutes', 60));
    end if;
  end if;
  select st.id, st.full_name, st.claim_code_used_at, st.date_of_birth, coalesce(sc.short_name, sc.name) as school_name into s
  from public.students st left join public.schools sc on sc.id = st.current_school_id
  where st.claim_code = v_code and st.deleted_at is null and st.merged_into_student_id is null;
  insert into public.code_attempts (kind, code, ip, user_id, success) values ('claim_lookup', left(v_code, 20), v_ip, auth.uid(), s.id is not null);
  if s.id is null then return jsonb_build_object('result', 'not_found'); end if;
  return jsonb_build_object('result', 'ok', 'used', s.claim_code_used_at is not null,
    'masked_name', public.mask_name(s.full_name), 'school_name', s.school_name,
    'has_dob', s.date_of_birth is not null,
    'relation', case when auth.uid() is not null and public.is_guardian_of(s.id, true) then 'guardian' else 'none' end,
    'student_id', case when auth.uid() is not null and public.is_guardian_of(s.id, true) then s.id end);
end $$;

-------------------------------------------------------------------------------
-- Bắt đầu kích hoạt bằng mã: luôn hỏi ngày sinh; chưa có ngày sinh → chặn (KP-R2, KP-R3)
-------------------------------------------------------------------------------
create or replace function public.claim_start(p_code text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_code text := public.normalize_code(p_code);
  s record;
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  select st.id, st.date_of_birth, st.claim_code_used_at, st.gender, st.golf_goals, st.golf_goals_other,
         coalesce(sc.requires_photo_consent, false) as requires_photo_consent into s
  from public.students st left join public.schools sc on sc.id = st.current_school_id
  where st.claim_code = v_code and st.deleted_at is null and st.merged_into_student_id is null;
  if s.id is null then raise exception 'claim_not_found' using errcode = 'P0002'; end if;
  if s.claim_code_used_at is not null then raise exception 'claim_used' using errcode = '22023'; end if;
  if public.is_trusted_for_student(s.id) then
    return jsonb_build_object('flow', 'A', 'trusted', true, 'needs_dob', s.date_of_birth is null,
      'requires_photo_consent', s.requires_photo_consent,
      'child', jsonb_build_object('gender', s.gender, 'golf_goals', s.golf_goals, 'golf_goals_other', s.golf_goals_other));
  end if;
  if public.has_other_account_guardian(s.id) then return jsonb_build_object('flow', 'A', 'blocked', 'other_guardian'); end if;
  if s.date_of_birth is null then return jsonb_build_object('flow', 'A', 'blocked', 'no_dob'); end if;
  if public.identity_locked(v_code) then return jsonb_build_object('flow', 'A', 'blocked', 'identity_locked'); end if;
  return jsonb_build_object('flow', 'A', 'trusted', false, 'identity', 'dob',
    'needs_dob', false, 'requires_photo_consent', s.requires_photo_consent);
end $$;

create or replace function public.claim_verify_identity(p_code text, p_answer text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_code text := public.normalize_code(p_code);
  v_student uuid;
  v_dob date;
  v_left int;
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  select id, date_of_birth into v_student, v_dob from public.students
  where claim_code = v_code and claim_code_used_at is null and deleted_at is null;
  if v_student is null then raise exception 'claim_not_found' using errcode = 'P0002'; end if;
  if v_dob is null then raise exception 'no_dob' using errcode = '22023'; end if;
  if public.identity_locked(v_code) then raise exception 'identity_locked' using errcode = '22023'; end if;
  if public.check_identity_answer(v_code, v_student, p_answer) then return jsonb_build_object('ok', true); end if;
  select public.setting_int('activation.max_identity_failures', 5) - count(*) into v_left from public.code_attempts
  where kind = 'identity' and code = v_code and not success
    and created_at > now() - make_interval(hours => public.setting_int('activation.identity_lock_hours', 24));
  return jsonb_build_object('ok', false, 'attempts_left', greatest(v_left, 0));
end $$;

create or replace function public.claim_complete(p_code text, p_data jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_code text := public.normalize_code(p_code);
  v_student uuid;
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  select id into v_student from public.students
  where claim_code = v_code and deleted_at is null and merged_into_student_id is null for update;
  if v_student is null then raise exception 'claim_not_found' using errcode = 'P0002'; end if;
  if (select claim_code_used_at from public.students where id = v_student) is not null then
    raise exception 'claim_used' using errcode = '22023';  -- R1: dùng một lần
  end if;
  if not public.is_trusted_for_student(v_student) then
    if public.has_other_account_guardian(v_student) then raise exception 'other_guardian' using errcode = '22023'; end if;
    if (select date_of_birth from public.students where id = v_student) is null then
      raise exception 'no_dob' using errcode = '22023';  -- KP-R3: không rơi về hỏi họ tên
    end if;
    if public.identity_locked(v_code) then raise exception 'identity_locked' using errcode = '22023'; end if;
    if not public.check_identity_answer(v_code, v_student, coalesce(p_data ->> 'identity_answer', '')) then
      raise exception 'identity_failed' using errcode = '22023';
    end if;
  end if;
  perform public.finish_guardian_link(v_student, p_data, 'claim_code', true);
  update public.students set claim_code_used_at = now() where id = v_student;
  return jsonb_build_object('student_id', v_student, 'link_status', 'active', 'matched', false, 'flow', 'A');
end $$;

-------------------------------------------------------------------------------
-- Phần chung khi hoàn tất liên kết: thêm KP1 (họ tên, SĐT phụ huynh) và KP2 (class_photo).
-- Giữ nguyên mọi hành vi cũ cho mã sổ (F2) và link mời (F3).
-------------------------------------------------------------------------------
create or replace function public.finish_guardian_link(
  p_student_id uuid, p_data jsonb, p_linked_via text, p_can_manage boolean default true)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_guardian uuid;
  v_child jsonb := coalesce(p_data -> 'child', '{}');
  v_cons jsonb := coalesce(p_data -> 'consents', '{}');
  v_rel text := nullif(p_data ->> 'relationship', '');
  v_parent_name text := nullif(btrim(coalesce(p_data ->> 'parent_name', '')), '');
  v_parent_phone text := nullif(btrim(coalesce(p_data ->> 'parent_phone', '')), '');
  v_goals text[];
  v_versions jsonb;
  v_profile record;
begin
  if coalesce((v_cons ->> 'terms')::boolean, false) is not true or coalesce((v_cons ->> 'privacy')::boolean, false) is not true then
    raise exception 'consent_required' using errcode = '22023';
  end if;
  if v_rel is null or v_rel not in ('father', 'mother', 'guardian', 'other') then
    raise exception 'relationship_required' using errcode = '22023';
  end if;
  if v_parent_name is not null and char_length(v_parent_name) > 100 then v_parent_name := left(v_parent_name, 100); end if;
  if v_parent_phone is not null and v_parent_phone !~ '^\+[1-9]\d{6,14}$' then
    raise exception 'invalid_phone' using errcode = '22023';
  end if;

  v_guardian := public.my_guardian_id();
  if v_guardian is null then
    select p2.full_name, p2.phone, p2.email into v_profile from public.profiles p2 where p2.user_id = v_uid;
    insert into public.guardians (user_id, full_name, phone, email)
    values (v_uid, coalesce(v_profile.full_name, v_parent_name), coalesce(v_profile.phone, v_parent_phone), v_profile.email)
    returning id into v_guardian;
  end if;
  update public.guardians
  set relationship_default = coalesce(relationship_default, v_rel),
      full_name = coalesce(nullif(full_name, ''), v_parent_name),
      phone = coalesce(phone, v_parent_phone)  -- SĐT chưa xác thực: chỉ điền khi còn trống, không ghi đè
  where id = v_guardian;

  if v_child ? 'golf_goals' then
    select coalesce(array_agg(x), '{}') into v_goals from jsonb_array_elements_text(v_child -> 'golf_goals') x;
  end if;
  begin
    update public.students
    set date_of_birth = coalesce(date_of_birth, nullif(v_child ->> 'date_of_birth', '')::date),
        gender = coalesce(nullif(v_child ->> 'gender', ''), gender),
        golf_goals = coalesce(v_goals, golf_goals),
        golf_goals_other = coalesce(nullif(v_child ->> 'golf_goals_other', ''), golf_goals_other)
    where id = p_student_id;
  exception when invalid_datetime_format then
    raise exception 'invalid_dob' using errcode = '22023';
  end;

  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (p_student_id, v_guardian, v_rel,
          not exists (select 1 from public.student_guardians x where x.student_id = p_student_id and x.is_primary and x.deleted_at is null
                        and exists (select 1 from public.guardians gg where gg.id = x.guardian_id and gg.user_id is not null)),
          p_can_manage, p_linked_via, 'active', now())
  on conflict (student_id, guardian_id) where deleted_at is null
  do update set relationship = excluded.relationship, status = 'active',
                can_manage = student_guardians.can_manage or excluded.can_manage,
                is_primary = student_guardians.is_primary or excluded.is_primary,
                linked_via = coalesce(student_guardians.linked_via, excluded.linked_via),
                linked_at = coalesce(student_guardians.linked_at, now());

  update public.students set activated_at = now() where id = p_student_id and activated_at is null;  -- R11

  select value into v_versions from public.app_settings where key = 'legal.versions';
  insert into public.consents (guardian_id, student_id, type, version, granted) values
    (v_guardian, null, 'terms', coalesce(v_versions ->> 'terms', 'v0'), true),
    (v_guardian, null, 'privacy', coalesce(v_versions ->> 'privacy', 'v0'), true),
    (v_guardian, p_student_id, 'leaderboard_name', coalesce(v_versions ->> 'terms', 'v0'), coalesce((v_cons ->> 'leaderboard_name')::boolean, false));
  -- KP2: ảnh buổi học gửi riêng cho gia đình — ghi khi màn kích hoạt có hỏi (không phụ thuộc cờ của trường)
  if v_cons ? 'class_photo' then
    insert into public.consents (guardian_id, student_id, type, version, granted)
    values (v_guardian, p_student_id, 'class_photo', coalesce(v_versions ->> 'terms', 'v0'), coalesce((v_cons ->> 'class_photo')::boolean, false));
  end if;
  -- Ảnh cho truyền thông: luồng mã trên phiếu luôn hỏi (KP2); luồng cũ chỉ ghi khi trường bắt buộc xin phép
  if v_cons ? 'photo' and (p_linked_via = 'claim_code' or exists (
        select 1 from public.students s join public.schools sc on sc.id = s.current_school_id
        where s.id = p_student_id and sc.requires_photo_consent)) then
    insert into public.consents (guardian_id, student_id, type, version, granted)
    values (v_guardian, p_student_id, 'photo', coalesce(v_versions ->> 'terms', 'v0'), coalesce((v_cons ->> 'photo')::boolean, false));
  end if;
  return v_guardian;
end $$;

-------------------------------------------------------------------------------
-- KP2 · Phụ huynh xem / đổi đồng ý ảnh buổi học trong mục Tài khoản
-------------------------------------------------------------------------------
create or replace function public.my_consents()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_guardian uuid := public.my_guardian_id();
begin
  if v_guardian is null then return '[]'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'student_id', s.id, 'full_name', s.full_name, 'can_manage', sg.can_manage,
      'photo_required', coalesce(sc.requires_photo_consent, false),
      'leaderboard_name', (select jsonb_build_object('granted', c.granted, 'at', c.granted_at) from public.consents c
                           where c.guardian_id = v_guardian and c.student_id = s.id and c.type = 'leaderboard_name' order by c.granted_at desc limit 1),
      'photo', (select jsonb_build_object('granted', c.granted, 'at', c.granted_at) from public.consents c
                where c.guardian_id = v_guardian and c.student_id = s.id and c.type = 'photo' order by c.granted_at desc limit 1),
      'class_photo', (select jsonb_build_object('granted', c.granted, 'at', c.granted_at) from public.consents c
                      where c.guardian_id = v_guardian and c.student_id = s.id and c.type = 'class_photo' order by c.granted_at desc limit 1))
      order by s.full_name)
    from public.student_guardians sg join public.students s on s.id = sg.student_id
    left join public.schools sc on sc.id = s.current_school_id
    where sg.guardian_id = v_guardian and sg.status = 'active' and sg.deleted_at is null and s.deleted_at is null), '[]');
end $$;

create or replace function public.set_consent(p_student_id uuid, p_type text, p_granted boolean)
returns void language plpgsql volatile security definer set search_path = public as $$
declare v jsonb;
begin
  if p_type not in ('leaderboard_name', 'photo', 'class_photo') then raise exception 'invalid_type' using errcode = '22023'; end if;
  if not public.can_manage_student(p_student_id) then raise exception 'forbidden' using errcode = '42501'; end if;
  select value into v from public.app_settings where key = 'legal.versions';
  -- clock_timestamp: mỗi lần đổi có thời điểm riêng (kể cả nhiều lần trong một giao dịch)
  insert into public.consents (guardian_id, student_id, type, version, granted, granted_at)
  values (public.my_guardian_id(), p_student_id, p_type, coalesce(v ->> 'terms', 'v0'), p_granted, clock_timestamp());
end $$;

-------------------------------------------------------------------------------
-- KP4 · Danh sách mã để in phiếu: admin và HLV của lớp; thêm has_dob, tên lớp/trường không cần ở đây
-------------------------------------------------------------------------------
drop function if exists public.class_claim_codes(uuid);
create function public.class_claim_codes(p_class_id uuid)
returns table (student_code text, full_name text, date_of_birth date, grade_class text, claim_code text, used boolean, has_dob boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  if not (public.is_admin() or public.class_live_can(p_class_id)) then raise exception 'forbidden' using errcode = '42501'; end if;
  return query
  select s.student_code, s.full_name, s.date_of_birth, s.current_grade_class, s.claim_code,
         s.claim_code_used_at is not null, s.date_of_birth is not null
  from public.enrollments e join public.students s on s.id = e.student_id
  where e.class_id = p_class_id and e.status = 'active' and s.deleted_at is null and s.merged_into_student_id is null
  order by s.full_name_normalized;
end $$;

do $$
begin
  revoke execute on function public.class_claim_codes(uuid) from public, anon;
  grant execute on function public.class_claim_codes(uuid) to authenticated;
end $$;
