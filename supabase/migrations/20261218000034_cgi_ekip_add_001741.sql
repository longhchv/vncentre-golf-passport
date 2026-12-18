-- Thêm một mã VNC vào ban tổ chức CGI (ekip).
update public.app_settings
   set value = value || '["VNC-001741"]'::jsonb
 where key = 'cgi_staff.codes' and not (value ? 'VNC-001741');
