-- Cấp chứng nhận CGI → tự tạo đơn hồ sơ HLV (coach_site_applications, trạng thái chờ duyệt).
-- Quy trình: (1) quản trị bấm "Cấp" chứng nhận trên trang giáo viên → (2) đơn hồ sơ HLV hiện trong hàng chờ duyệt
-- hồ sơ mới của coach.vncentre.net → (3) quản trị duyệt (nhóm CGI) thì tài khoản mới vào được phần HLV.
-- Bỏ qua nếu tài khoản đã là HLV được duyệt hoặc đã có đơn đang chờ / đã duyệt.

create or replace function public.cgi_teacher_admin_set(p_id uuid, p_status text, p_cert_url text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; v_slug text; v_base text; v_app uuid;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_status not in ('registered', 'certified', 'cancelled') then raise exception 'status_invalid' using errcode = '22023'; end if;
  update public.cgi_teacher_regs set status = p_status,
         cert_url = case when p_status = 'certified' then nullif(btrim(coalesce(p_cert_url, '')), '') else cert_url end,
         cert_issued_at = case when p_status = 'certified' then coalesce(cert_issued_at, current_date) else cert_issued_at end,
         updated_at = now()
   where id = p_id returning * into r;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;

  if r.status = 'certified'
     and not exists (select 1 from public.coach_site_claims where user_id = r.user_id and status = 'approved')
     and not exists (select 1 from public.coach_site_applications where user_id = r.user_id and status in ('pending', 'approved')) then
    v_base := left(trim(both '-' from regexp_replace(public.normalize_name(r.full_name), '[^a-z0-9]+', '-', 'g')), 60);
    if v_base !~ '^[a-z0-9][a-z0-9-]{1,79}$' then v_base := 'hlv-cgi'; end if;
    v_slug := v_base;
    if exists (select 1 from public.coach_site_applications where slug = v_slug and status in ('pending', 'approved'))
       or exists (select 1 from public.coach_site_claims where coach_slug = v_slug and status in ('pending', 'approved')) then
      v_slug := v_base || '-' || r.course;
    end if;
    if exists (select 1 from public.coach_site_applications where slug = v_slug and status in ('pending', 'approved'))
       or exists (select 1 from public.coach_site_claims where coach_slug = v_slug and status in ('pending', 'approved')) then
      v_slug := v_base || '-' || substr(md5(r.id::text), 1, 4);
    end if;
    insert into public.coach_site_applications (user_id, slug, name, province, data, private)
    values (r.user_id, v_slug, left(btrim(r.full_name), 80), null, '{}'::jsonb,
            jsonb_strip_nulls(jsonb_build_object(
              'phone', nullif(left(btrim(coalesce(r.phone, '')), 40), ''),
              'from_list', 'Cấp chứng nhận ' || upper(r.course) || ' ngày ' || to_char(r.cert_issued_at, 'DD/MM/YYYY')
                           || coalesce(' · ' || nullif(btrim(r.school), ''), ''),
              'note', 'Tạo tự động khi cấp chứng nhận CGI trên trang giáo viên')))
    returning id into v_app;
    insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
    values (auth.uid(), 'coach_site.apply', 'coach_site_application', v_app,
            jsonb_build_object('slug', v_slug, 'name', r.full_name, 'from', 'cgi_teacher_cert'));
  end if;

  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.admin_set', 'cgi_teacher_reg', r.id, jsonb_build_object('status', r.status));
  return to_jsonb(r) || jsonb_build_object('coach_application', v_app);
end $$;

revoke execute on function public.cgi_teacher_admin_set(uuid, text, text) from public, anon;
grant execute on function public.cgi_teacher_admin_set(uuid, text, text) to authenticated;
