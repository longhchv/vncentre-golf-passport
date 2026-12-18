-- Ekip ban tổ chức nhận diện thêm theo email tài khoản (lưu dạng md5, không lưu email thô trong kho mã công khai).
insert into public.app_settings (key, value, description_vi, description_en, is_public)
select 'cgi_staff.email_md5', '["b6d14536d675e589293fadd3c3fecdab"]'::jsonb,
       'cgi.vncentre.net: md5 email tài khoản ekip ban tổ chức', 'cgi.vncentre.net: md5 of organizing crew account emails', false
where not exists (select 1 from public.app_settings where key = 'cgi_staff.email_md5');

create or replace function public.cgi_is_ekip()
returns boolean language plpgsql stable security definer set search_path = public as $$
declare code text; em text;
begin
  if auth.uid() is null then return false; end if;
  code := upper(coalesce(public.auth_my_identity() ->> 'student_code', ''));
  if code <> '' and exists (select 1 from public.app_settings s, jsonb_array_elements_text(s.value) c
                             where s.key = 'cgi_staff.codes' and upper(c) = code) then return true; end if;
  select lower(btrim(email)) into em from auth.users where id = auth.uid();
  return em is not null and exists (select 1 from public.app_settings s, jsonb_array_elements_text(s.value) c
                                     where s.key = 'cgi_staff.email_md5' and c = md5(em));
end $$;
