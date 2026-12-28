-- Khi thầy cô đã được cấp chứng nhận rồi mới nhận tài khoản: tự tạo đơn hồ sơ HLV cho coach.vncentre.net.
create or replace function public.cgi_cert_coach_app(p_reg uuid)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; v_slug text; v_base text; v_app uuid;
begin
  select * into r from public.cgi_teacher_regs where id = p_reg;
  if r.id is null then return null; end if;
  if r.status = 'certified' and r.user_id is not null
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
  return v_app;
end $$;
revoke execute on function public.cgi_cert_coach_app(uuid) from public, anon, authenticated;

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
  if r.status = 'certified' then perform public.cgi_cert_coach_app(r.id); end if;
  return jsonb_build_object('ok', true, 'course', r.course);
end $$;
