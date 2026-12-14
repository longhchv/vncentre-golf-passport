# 37 · cgi.vncentre.net dùng chung đăng nhập Golf Passport

Ngày: 14/12/2026. Người yêu cầu: Vũ Anh Long · Người soạn: Minh (Claude). Liên quan: spec 35 (coach), spec 36 (golftre).

## Mục đích
Trang HLV Golf Cộng đồng CGI Việt Nam (cgi.vncentre.net) công khai danh sách HLV, các khoá, album, tin tức. Riêng **link app soạn giáo án** (pe.vncentre.net) chỉ hiện khi người xem đã đăng nhập Golf Passport **và** là HLV đã được VN Centre xác nhận (có hồ sơ HLV được duyệt trên coach.vncentre.net) hoặc admin.

## Luồng
1. Trên cgi bấm **"Đăng nhập để soạn giáo án"** → `https://app.vncentre.net/sso?app=cgi&return=https://cgi.vncentre.net/?gp=1#hlv`.
2. Golf Passport đăng nhập như thường rồi trả về `return` kèm `?code=` (một lần, 2 phút).
3. Trang cgi gọi `POST /functions/v1/login-link { action: 'sso_session', app: 'cgi', code }` → `{ token_hash }` → `supabase.auth.verifyOtp({ token_hash, type: 'magiclink' })` → phiên riêng trên cgi.
4. Trang gọi `coach_site_me()`: `is_admin` hoặc có `claims` trạng thái `approved` → hiện link app soạn giáo án. Chưa được xác nhận → hiện hướng dẫn gửi yêu cầu bổ sung trên coach.vncentre.net.

## Thay đổi
| Chỗ | Nội dung |
|---|---|
| Migration `20261214000001_cgi_site_sso.sql` | Thêm `cgi` vào `sso.apps` (về `cgi.vncentre.net`). |
| Edge Function `login-link` | `SESSION_APPS` thêm `cgi`. |

Không thêm bảng, không đổi quyền. Triển khai: Actions → Áp lên Supabase, migrations = true, functions = `login-link`, email_templates = false.
