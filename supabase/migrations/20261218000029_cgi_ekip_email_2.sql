-- Thêm email tài khoản ekip (md5) vào danh sách ban tổ chức.
update public.app_settings set value = value || '["501ba898cfc7d951b7bd1310b51768f4"]'::jsonb
 where key = 'cgi_staff.email_md5' and not (value ? '501ba898cfc7d951b7bd1310b51768f4');
