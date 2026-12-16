-- 1) TH Tô Vĩnh Diện thêm 1 suất (mã giữ nguyên TVD2 để không làm lẫn người đã nhận mã).
update public.cgi_foc_codes set seats = 3 where code = 'TVD2';

-- 2) Quản trị gán / đổi / bỏ mã suất miễn phí cho một học viên (người quên nhập mã khi đăng ký).
--    Còn suất -> granted; hết suất -> waitlist (quản trị duyệt tiếp như thường). p_code rỗng = bỏ mã.
create or replace function public.cgi_foc_admin_assign(p_reg uuid, p_code text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; f public.cgi_foc_codes; v_used int;
        v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where id = p_reg for update;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if v_code = '' then
    update public.cgi_teacher_regs set foc_code = null, foc_status = null, updated_at = now() where id = r.id returning * into r;
  elsif r.foc_code is distinct from v_code then
    perform pg_advisory_xact_lock(hashtext('cgi_foc:' || v_code));
    select * into f from public.cgi_foc_codes where code = v_code;
    if f.code is null or f.course <> r.course then raise exception 'foc_invalid' using errcode = '22023'; end if;
    select count(*) into v_used from public.cgi_teacher_regs
     where foc_code = v_code and foc_status = 'granted' and status <> 'cancelled' and id <> r.id;
    update public.cgi_teacher_regs set foc_code = v_code,
           foc_status = case when v_used < f.seats then 'granted' else 'waitlist' end, updated_at = now()
     where id = r.id returning * into r;
  end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.foc_assign', 'cgi_teacher_reg', r.id, jsonb_build_object('foc_code', r.foc_code, 'foc_status', r.foc_status));
  return jsonb_build_object('id', r.id, 'foc_code', r.foc_code, 'foc_status', r.foc_status);
end $$;
revoke all on function public.cgi_foc_admin_assign(uuid, text) from public, anon;
grant execute on function public.cgi_foc_admin_assign(uuid, text) to authenticated;
