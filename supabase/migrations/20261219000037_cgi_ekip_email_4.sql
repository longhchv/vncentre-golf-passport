-- Thêm email tài khoản ekip (md5) vào danh sách ban tổ chức.
update public.app_settings set value = value || '["c1059cbbbbd2c7cd34e4587b7641f122"]'::jsonb
 where key = 'cgi_staff.email_md5' and not (value ? 'c1059cbbbbd2c7cd34e4587b7641f122');
