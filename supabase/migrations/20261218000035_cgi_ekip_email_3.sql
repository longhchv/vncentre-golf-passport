-- Thêm email tài khoản ekip (md5) vào danh sách ban tổ chức.
update public.app_settings set value = value || '["b1d73534a2820be2858aee10855f4b8d"]'::jsonb
 where key = 'cgi_staff.email_md5' and not (value ? 'b1d73534a2820be2858aee10855f4b8d');
