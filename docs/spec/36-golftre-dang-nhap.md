# 36 · golftre.vncentre.net dùng chung đăng nhập Golf Passport

Ngày: 08/12/2026. Liên quan: spec 34 mục 2.4 (`/sso`, `sso_session`), spec 35 (coach.vncentre.net làm cùng cách).

## Mục đích
Trang "Golf trẻ Việt Nam" (golftre.vncentre.net) công khai tin tức, giải đấu, bảng xếp hạng. Riêng danh sách bài báo, video chi tiết của từng golfer (mục Danh bạ golfer trẻ, Gương mặt nổi bật) chỉ hiện khi người xem đã đăng nhập Golf Passport (mã VNC) — để kéo phụ huynh, golfer tạo / dùng tài khoản Golf Passport.

## Luồng
1. Trên golftre bấm **"Đăng nhập bằng VN Centre"** → `https://app.vncentre.net/sso?app=golftre&return=https://golftre.vncentre.net/?gp=1#danh-ba`.
2. Chưa đăng nhập app → trang đăng nhập (SĐT hoặc email + mật khẩu, Google…) rồi quay lại `/sso`; đã đăng nhập → về `return` kèm `?code=` (một lần, 2 phút).
3. golftre gọi `POST /functions/v1/login-link { action: 'sso_session', app: 'golftre', code }` → `{ token_hash }` → `supabase.auth.verifyOtp({ token_hash, type: 'magiclink' })` → phiên riêng trên golftre.

## Thay đổi
| Chỗ | Nội dung |
|---|---|
| Migration `20261208000001_golftre_site_sso.sql` | Thêm `golftre` vào `sso.apps` (về `golftre.vncentre.net`). |
| Edge Function `login-link` | `SESSION_APPS` thêm `golftre`. |

Không thêm bảng; golftre không đọc dữ liệu học viên. Dữ liệu bài báo / video là dữ liệu công khai của trang golftre, chỉ được hiện sau khi có phiên hợp lệ.
