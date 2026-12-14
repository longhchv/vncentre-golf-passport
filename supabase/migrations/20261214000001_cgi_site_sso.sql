-- cgi.vncentre.net (HLV Golf Cộng đồng CGI Việt Nam) dùng chung đăng nhập Golf Passport — giống coach (spec 35), golftre (spec 36).
--   Trang CGI: nút "Đăng nhập bằng VN Centre" → https://app.vncentre.net/sso?app=cgi&return=https://cgi.vncentre.net/?gp=1#hlv
--   → quay về kèm ?code= → POST /functions/v1/login-link { action: 'sso_session', app: 'cgi', code } → phiên riêng trên cgi.
--   Đăng nhập rồi, trang gọi coach_site_me(): tài khoản có hồ sơ HLV đã được duyệt (hoặc admin) mới thấy link app soạn giáo án.
-- Không thêm bảng, không đọc dữ liệu học viên: chỉ thêm tên miền vào sso.apps.

update public.app_settings
   set value = value || '{"cgi": ["cgi.vncentre.net"]}'::jsonb
 where key = 'sso.apps' and not (value ? 'cgi');
