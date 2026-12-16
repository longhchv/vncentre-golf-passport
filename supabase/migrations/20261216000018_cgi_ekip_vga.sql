-- Ekip VGA hỗ trợ khoá CGI: được vào trang Điểm danh và Ban tổ chức (không có tài liệu Tutor, không chấm điểm).
-- Danh sách mã VNC ở app_settings 'cgi_staff.codes'; thêm người = thêm mã vào mảng.
insert into public.app_settings (key, value, description_vi, description_en, is_public)
select 'cgi_staff.codes', '["VNC-001738","VNC-001886","VNC-001887"]'::jsonb,
       'cgi.vncentre.net: mã VNC ekip ban tổ chức (điểm danh, trang ban tổ chức; không chấm điểm)',
       'cgi.vncentre.net: VNC codes of organizing crew (check-in, organizer page; no scoring)', false
where not exists (select 1 from public.app_settings where key = 'cgi_staff.codes');

create or replace function public.cgi_is_ekip()
returns boolean language plpgsql stable security definer set search_path = public as $$
declare code text;
begin
  if auth.uid() is null then return false; end if;
  code := upper(coalesce(public.auth_my_identity() ->> 'student_code', ''));
  return code <> '' and exists (
    select 1 from public.app_settings s, jsonb_array_elements_text(s.value) c
     where s.key = 'cgi_staff.codes' and upper(c) = code);
end $$;

create or replace function public.cgi_is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin() or public.cgi_is_tutor() or public.cgi_is_ekip();
$$;

create or replace function public.cgi_staff_role()
returns text language sql stable security definer set search_path = public as $$
  select case when public.is_admin() then 'admin' when public.cgi_is_tutor() then 'tutor'
              when public.cgi_is_ekip() then 'ekip' end;
$$;

-- Chấm điểm: chỉ quản trị và National Tutor.
create or replace function public.cgi_staff_score(p_reg uuid, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; s public.cgi_scores;
begin
  if not (public.is_admin() or public.cgi_is_tutor()) then raise exception 'forbidden' using errcode = '42501'; end if;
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

do $$ declare f text; begin
  foreach f in array array['public.cgi_is_ekip()', 'public.cgi_staff_role()'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
