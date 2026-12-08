# 35 · coach.vncentre.net: HLV đăng nhập bằng VN Centre, tự cập nhật hồ sơ, góp bài

Bản 1 · 07/12/2026 · Người yêu cầu: Vũ Anh Long · Người soạn: Minh (Claude).
Liên quan: spec 34 mục 2.4 (đăng nhập bằng VN Centre, `sso_session`), spec 33 (cấp mã VNC cho web ngoài).

## Mục tiêu (anh Long chốt 07/12/2026)

Trang **Vietnam Golf Coach** (coach.vncentre.net, Cloudflare Pages, trang tĩnh) cho HLV **tự đăng nhập** và tự gửi cập nhật hồ sơ, mẹo, bài học, lớp/sự kiện. **VN Centre duyệt rồi mới hiện công khai.** Đăng nhập dùng chung tài khoản Golf Passport (cách 1), không làm hệ đăng nhập riêng. Mỗi HLV đăng nhập là một tài khoản có mã VNC.

## Luồng

1. Trên coach.vncentre.net, HLV bấm **"Đăng nhập bằng VN Centre"** → `https://app.vncentre.net/sso?app=coach&return=https://coach.vncentre.net/#ho-so-cua-toi`.
2. Golf Passport đăng nhập như thường (email mã 6 số, Google/Apple/Facebook), rồi trả về `https://coach.vncentre.net/?code=<mã>#ho-so-cua-toi`.
3. Trang coach gọi `POST /functions/v1/login-link { action: 'sso_session', app: 'coach', code }` → `{ token_hash }` → `supabase.auth.verifyOtp({ token_hash, type: 'magiclink' })`. Trang coach có **phiên riêng của cùng tài khoản** (cách app Handicap đang làm, không chuyền refresh token qua địa chỉ).
4. Lần đầu: HLV chọn hồ sơ của mình trên trang → **"Đây là hồ sơ của tôi"** (`coach_site_claim`) → VN Centre gọi xác minh rồi duyệt.
5. Đã là chủ hồ sơ: gửi cập nhật (học phí, lịch dạy, nơi dạy, giới thiệu, chuyên môn, Zalo/Facebook/website công khai, thành tích, bằng mới…) và góp mẹo, bài học, lớp/sự kiện (`coach_site_submit`). Bài đang chờ rút lại được.
6. Admin VN Centre (vai trò `admin` của Golf Passport) duyệt trên chính coach.vncentre.net (`#duyet-hlv`), có thể sửa câu chữ trước khi đăng.
7. Trang công khai gọi `coach_site_public()` (không cần đăng nhập) để ghép phần đã duyệt lên hồ sơ và mục Mẹo/Bài học/Lớp.

## Thành phần (PR này)

| Thành phần | Nội dung |
|---|---|
| Migration `20261207000001_coach_site.sql` | Thêm `coach` vào `sso.apps` (về `coach.vncentre.net`). Bảng `coach_site_claims`, `coach_site_posts` (RLS: chủ tài khoản và admin đọc; không ai ghi thẳng). Hàm HLV: `coach_site_me`, `coach_site_claim`, `coach_site_submit`, `coach_site_withdraw`. Hàm admin: `coach_site_admin_queue`, `coach_site_review_claim`, `coach_site_review_post`. Công khai: `coach_site_public` (anon). Cài đặt `coach_site.pending_posts_max` (20), `coach_site.pending_claims_max` (3). Nhật ký `audit_logs`. |
| Edge Function `login-link` | `sso_session` nhận thêm `app` (`hdcp` mặc định như cũ, hoặc `coach`). App khác → `invalid_app`. |
| Kiểm thử `supabase/tests/077_coach_site.sql` | 6 nhóm tình huống ở đầu file. |

## Quy tắc

- **Chỉ nhận trường đã định** (`coach_site_clean`), mọi giá trị là chữ có giới hạn độ dài; `online` là đúng/sai; đường dẫn phải `https`; Zalo là số; bỏ khoảng trắng thừa, bỏ trường rỗng. Trường lạ → lỗi `invalid_field`.
- Cập nhật hồ sơ, hoặc bài ghi tên hồ sơ: người gửi phải là **chủ hồ sơ đã được duyệt**. Mẹo/bài không ghi tên hồ sơ thì tài khoản nào cũng gửi được (VN Centre duyệt).
- Mỗi hồ sơ trên trang chỉ **một** chủ được duyệt. Thu hồi chủ hồ sơ → các cập nhật và bài ghi tên hồ sơ của người đó **thôi hiện** ngay; người khác xin được.
- Trang công khai **không** trả tài khoản, email, SĐT của người gửi. Thông tin liên hệ chỉ hiện khi chính HLV điền vào ô công khai (trang ghi rõ "sẽ hiện công khai").
- Hồ sơ công khai = gộp các cập nhật đã duyệt theo thứ tự duyệt; bản sau ghi đè trường trùng.
- Ảnh đại diện và bản chụp chứng chỉ: **đợt này chưa tải lên**, HLV gửi qua Zalo/Hotline VN Centre 0835 701 111. Để đợt sau (bucket riêng, duyệt ảnh).

## Việc cần làm trên máy anh Long (Claude Code)

1. Đọc PR, chạy `npm run test:db` (có `077_coach_site.sql`).
   Minh đã chạy `073`, `076`, `077` trên PostgreSQL 16 dựng từ toàn bộ migration (giả lập lược đồ auth/storage của Supabase): cả ba **ALL_OK**. Bộ kiểm thử đầy đủ cần chạy trên staging như mọi lần; vài file cũ không chạy được trên bản giả lập do khác quyền/hạt giống dữ liệu, không liên quan PR này.
2. Áp migration lên Supabase như các đợt trước.
3. Triển khai lại function: `supabase functions deploy login-link`.
4. Không cần secret mới. Gửi Minh: **URL dự án Supabase** và **anon key** (khoá công khai, đã có trong bản build của app) để trang coach gọi `login-link` và các hàm trên.

## Phía coach.vncentre.net (Minh làm sau khi PR được áp)

- Nút "Đăng nhập bằng VN Centre" ở trang Dành cho HLV và ở từng hồ sơ ("Đây là hồ sơ của tôi?").
- Trang `#ho-so-cua-toi`: mã VNC, hồ sơ đã nhận / đang chờ, mẫu cập nhật hồ sơ, mẫu góp mẹo/bài học/lớp, danh sách bài đã gửi và trạng thái, nút rút bài.
- Trang `#duyet-hlv` (chỉ admin): duyệt nhận hồ sơ (kèm tên, mã VNC, email/SĐT để gọi xác minh), duyệt bài (sửa câu chữ trước khi đăng).
- Khi tải trang: gọi `coach_site_public()`, ghép phần đã duyệt lên dữ liệu tĩnh; trang tĩnh `/hlv/<id>/` cập nhật ở lần dựng lại kế tiếp.
- Mẫu "HLV cập nhật, góp bài" hiện tại (soạn rồi gửi qua Zalo) giữ làm cách phụ.

## Bổ sung 07/12/2026: câu chuyện học viên và lời cảm ơn (anh Long duyệt)

Migration `20261207000002_coach_site_story_thanks.sql`, kiểm thử `078_coach_site_story_thanks.sql`.

| Loại | Ai gửi | Trường | Quy tắc |
|---|---|---|---|
| `story` (câu chuyện học viên "trước và sau") | HLV là chủ hồ sơ | title, student (mô tả ẩn danh), before, after, duration, body, video, consent | Bắt buộc `consent = true`: HLV xác nhận đã có đồng ý của học viên, với các con là của bố mẹ. Không ghi họ tên đầy đủ, không ảnh các con. |
| `thanks` (lời cảm ơn, không chấm sao) | Tài khoản bất kỳ (học viên, phụ huynh) | message, from_label, relation | Gửi cho một hồ sơ HLV, kể cả hồ sơ chưa có chủ; không tự cảm ơn hồ sơ của mình (`own_profile`). |

Cả hai chỉ hiện sau khi VN Centre duyệt. `coach_site_public` trả thêm hai loại này; lời cảm ơn hiện kể cả khi hồ sơ chưa có chủ.

## Bổ sung 08/12/2026: HLV mới tự tạo hồ sơ, tải ảnh bằng (anh Long duyệt)

Migration `20261208100000_coach_site_new_profile.sql`, kiểm thử `081_coach_site_new_profile.sql`.

- `coach_site_applications`: đơn tạo hồ sơ mới. Công khai sau duyệt: họ tên, tỉnh, ảnh chân dung, các trường hồ sơ (`coach_site_clean('profile')`). Chỉ admin xem: số điện thoại xác minh, ghi chú, khoá học (nếu chọn từ danh sách CGI). Bắt buộc tick đồng ý đăng công khai. Mỗi tài khoản một đơn đang mở.
- `coach_site_certs`: bằng HLV tải lên (tên bằng, nơi cấp, năm, ảnh/PDF bản gốc). Gắn với đơn của mình hoặc hồ sơ mình là chủ. Ảnh bằng không bao giờ công khai; chỉ tên bằng đã xác minh hiện trên hồ sơ.
- Kho `coach-site-photos` (công khai, 3 MB, ảnh) và `coach-site-certs` (riêng tư, 8 MB, ảnh/PDF). Đường dẫn `{user_id}/{tệp}`; chỉ được tải vào thư mục của mình; admin xem ảnh bằng qua link có hạn.
- Admin: `coach_site_admin_apps`, `coach_site_review_app` (chọn nhóm pga/pga1/kor/cgi/spec, sửa câu chữ; duyệt xong tạo quyền chủ hồ sơ, gắn bài đã gửi trước đó), `coach_site_review_cert`.
- `coach_site_public` trả thêm `new_profiles` và `certs` (đã xác minh), không có số điện thoại, email, đường dẫn ảnh bằng.
