-- Anh Long duyệt 24/12/2026: thêm anh làm bố (người giám hộ thứ hai, có quyền quản lý) của VNC-077737.
-- Tài khoản riêng của học viên và người giám hộ chính giữ nguyên. Tài khoản anh Long nhận theo hồ sơ con đã liên kết VNC-002279.
do $$
declare v_student uuid := public.vnc_student_id('077737'); v_g uuid[];
begin
  select array_agg(distinct g.id) into v_g
  from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id join public.profiles p on p.user_id = g.user_id
  where sg.student_id = public.vnc_student_id('002279') and sg.status = 'active' and sg.deleted_at is null and g.deleted_at is null
    and p.full_name = 'Vũ Anh Long';
  if v_student is null or coalesce(cardinality(v_g), 0) <> 1 then
    raise notice 'Bỏ qua: không xác định được đúng một tài khoản (%).', coalesce(cardinality(v_g), 0);
    return;
  end if;
  insert into public.student_guardians (student_id, guardian_id, relationship, is_primary, can_manage, linked_via, status, linked_at)
  values (v_student, v_g[1], 'father', false, true, 'admin', 'active', now())
  on conflict (student_id, guardian_id) where deleted_at is null
  do update set relationship = 'father', can_manage = true, status = 'active';
  raise notice 'Đã liên kết VNC-077737.';
end $$;
