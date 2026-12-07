-- golftre.vncentre.net (Golf trẻ Việt Nam) dùng chung đăng nhập Golf Passport — giống coach.vncentre.net (spec 35).
--   Trang golftre: nút "Đăng nhập bằng VN Centre" → https://app.vncentre.net/sso?app=golftre&return=https://golftre.vncentre.net/...
--   → quay về kèm ?code= → POST /functions/v1/login-link { action: 'sso_session', app: 'golftre', code } → phiên riêng trên golftre.
--   Đăng nhập rồi mới xem danh sách bài báo, video chi tiết của từng golfer trong mục Danh bạ / Gương mặt nổi bật.
-- Không thêm bảng, không đọc dữ liệu học viên: chỉ thêm tên miền vào sso.apps.

update public.app_settings
   set value = value || '{"golftre": ["golftre.vncentre.net"]}'::jsonb
 where key = 'sso.apps' and not (value ? 'golftre');
