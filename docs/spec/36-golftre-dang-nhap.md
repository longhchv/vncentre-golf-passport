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

## Phần 2 · Nội dung trang và trang quản trị (08/12/2026)
Anh Long chốt: toàn bộ nội dung trang golftre lưu trong Golf Passport, có trang quản trị; cấp thêm quyền biên tập cho vài người.

| Chỗ | Nội dung |
|---|---|
| Migration `20261208000002_golftre_content.sql` | Bảng `golftre_items` (kind: event, face, golfer, news, video, sponsor, club, gallery, ranking; `data` jsonb giữ đúng cấu trúc trang; `sort`, `published`). Bảng `golftre_editors` (quyền biên tập riêng trang golftre, không đụng `user_roles`). Kho ảnh công khai `golftre`. Hàm: `golftre_public` (anon), `golftre_me`, `golftre_admin_all`, `golftre_save`, `golftre_delete`, `golftre_reorder` (admin hoặc biên tập), `golftre_editors_list`, `golftre_editor_grant` (theo email / SĐT), `golftre_editor_revoke` (chỉ admin). Nhật ký `audit_logs` (entity_type `golftre_item`). |
| Migration `20261208000003_golftre_seed.sql` | Nạp nội dung hiện có của trang (chỉ khi loại đó còn trống). |
| Edge Function `golftre-bridge` | Lịch tự động (tin tức, BXH) gọi từ Chrome (có CORS) bằng header `X-Golftre-Key`: `list`, `upsert` theo (kind, slug), `image` (tải ảnh vào `golftre/auto/`). Chỉ lưu mã băm khoá trong `app_settings` `golftre.bridge_key_sha256`. `verify_jwt = false`. |

Trang quản trị: `https://golftre.vncentre.net/quan-tri.html`, "Đăng nhập bằng VN Centre" (app `golftre`). Trang công khai đọc `golftre_public()`; lỗi mạng thì dùng bản dự phòng có sẵn trong trang.

Triển khai: Actions → Áp lên Supabase, migrations = true, functions = `login-link golftre-bridge`, email_templates = false.
