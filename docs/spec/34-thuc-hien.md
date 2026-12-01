# 34 · Ghi chú thực hiện: đăng nhập không cần nhớ mã VNC

Bản giao việc gốc (giữ nguyên văn): `34-dang-nhap-khong-can-ma-vnc.md`. Tên gốc của file là "16-giao-viec-…" nhưng số 16 đã dùng cho `16-giao-viec-otp-qua-email.md`, nên đặt số 34.
Làm ngày 01/12/2026. Migration `20261201000002_login_without_vnc.sql`, Edge Function mới `login-link`, thêm 2 lệnh vào `league-bridge`.

## Anh Long chốt (01/12/2026)

| Câu hỏi | Chốt |
|---|---|
| Đường dẫn /vao cho phụ huynh chưa có tài khoản | Tạo tài khoản với email nội bộ ẩn `g-<id>@noemail.vncentre.net` (người dùng không thấy), rồi mời thêm email thật, xác nhận bằng mã 6 số. Không tin email ghi trong đơn khi chưa xác nhận |
| "Gắn guardians.user_id" khi tài khoản đã có dòng phụ huynh riêng | Một tài khoản chỉ gắn một dòng `guardians`. Nhận con = chuyển liên kết con (và đồng ý ảnh, bảng xếp hạng) sang dòng của tài khoản; dòng cũ hết liên kết thì đánh dấu đã gộp (`deleted_at`), không xoá. Tài khoản chưa có dòng nào và nhận đủ các con của dòng đó → gắn luôn `user_id` |
| Hai chỗ đang tự nối không hỏi (đăng ký bằng OTP; spec 33) | Giữ nguyên |

## 2.1 Tự nhận con theo email đã xác thực

- `my_guardian_claims()`: các con của dòng `guardians` chưa nối tài khoản, email trùng email **đã xác thực** của tài khoản (chữ thường, bỏ khoảng trắng). Trả tên viết tắt (`mask_name`), năm sinh, nơi đăng ký (`linked_via`), trường. Email chưa xác thực hoặc email ẩn → danh sách rỗng.
- `my_guardian_claim(p_claim, p_dismiss)`: nhận các con được tick; bạn bị bỏ tick ghi là "không phải con tôi", không hỏi lại. Nhật ký: bảng `guardian_claim_log` (mỗi con một dòng: ai, lúc nào, từ dòng phụ huynh nào) và `audit_logs` (`guardian.claim_by_email`).
- Màn `/claim-children` hiện sau đăng nhập (sau bước Chào mừng nếu là tài khoản mới). "Để sau" thì không hỏi lại trong phiên; trang phụ huynh có dải nhắc.

## 2.2 Tìm lại hồ sơ của con

- `/app/find-phone` (nút ở trang đăng nhập, tab Phụ huynh, và ở trang phụ huynh). Nhập tên con + năm sinh + SĐT đã đăng ký.
- `find_child_by_phone`: khớp → tạo `link_requests` (`method = 'manual_review'`, `payload.source = 'phone_lookup'`) cho admin duyệt bằng luồng step 11 có sẵn, kèm thông báo "Đang chờ VN Centre xác nhận". Không trả thông tin con.
- Giới hạn lần thử không khớp: 5 lần / tài khoản / 24 giờ, 20 lần / IP / giờ (cài đặt `find_child.phone_fail_per_day`, `find_child.phone_fail_per_ip_hour`). Ghi `code_attempts` kind `child_phone_lookup`.

## 2.3 Đường dẫn đăng nhập /vao/<mã>

- Admin: hồ sơ học viên → **Tạo đường dẫn đăng nhập** (`login_link_create`, admin / HLV trưởng). Có nút chép lời nhắn Zalo.
- App giải: `league-bridge` `{ action: 'login_link', vnc }`.
- Mã ngẫu nhiên 32 ký tự, chỉ lưu dạng băm SHA-256 (bảng `login_links`), dùng 1 lần, hết hạn 7 ngày (`login_link.ttl_days`).
- Trang `/vao/<mã>` không chạy gì khi tải (không effect, không query). Chỉ khi bấm **Vào hồ sơ của con** mới gọi Edge Function `login-link` (`redeem`):
  1. kiểm tra mã;
  2. phụ huynh chưa có tài khoản thì tạo tài khoản email ẩn;
  3. đánh dấu đã dùng;
  4. trả `token_hash` để trình duyệt `verifyOtp` lấy phiên.
- Tài khoản có email ẩn → màn "Thêm email để lần sau tự đăng nhập" (dùng lại thẻ Email của trang Tài khoản, mã 6 số qua `auth-otp`).
- Phụ huynh đã có tài khoản nhưng chưa có email **đã xác thực** (chỉ SĐT, hoặc email gõ khi đăng ký mà chưa xác nhận): được gán email ẩn để tạo phiên, rồi cũng được mời thêm email. Không dùng email chưa xác thực để tạo phiên, vì mở phiên sẽ đánh dấu email đó là đã xác thực.

## 2.4 "Đăng nhập bằng VN Centre"

- `app.vncentre.net/sso?app=<tên>&return=<địa chỉ>`. `return` phải là `https` và đúng tên miền của app trong cài đặt `sso.apps` (mặc định `league` → `league.vncentre.net`, `hdcp` → `hdcp.vncentre.net`). Thêm app mới = sửa cài đặt.
- Chưa đăng nhập thì qua trang đăng nhập; đi qua bước Chào mừng và màn nhận con thì vẫn giữ đường quay về.
- Quay về `return` kèm `?code=<mã đổi>`: mã dùng 1 lần, 2 phút, gắn với đúng app (bảng `sso_codes`, lưu dạng băm).
- App giải: Worker gọi `league-bridge` `{ action: 'sso_exchange', code }`.

### App Handicap (hdcp.vncentre.net) dùng chung đăng nhập thế nào

App Handicap dùng chung máy chủ Supabase và chung tài khoản, nhưng là trang web riêng (tên miền khác), nên không đọc được phiên đăng nhập của app.vncentre.net. Không chuyền access/refresh token qua địa chỉ: hai nơi dùng chung một refresh token thì Supabase coi là dùng lại và thu hồi cả phiên.

Cách đã làm — **cùng luồng /sso, nhưng đổi mã lấy phiên riêng**:
1. Nút "Đăng nhập bằng VN Centre" trên app Handicap → `https://app.vncentre.net/sso?app=hdcp&return=https://hdcp.vncentre.net/<trang>`.
2. Về lại với `?code=…`. App Handicap gọi Edge Function `login-link` từ trình duyệt: `POST /functions/v1/login-link { action: 'sso_session', code }` → `{ token_hash, type: 'magiclink' }`.
3. App Handicap gọi `supabase.auth.verifyOtp({ token_hash, type: 'magiclink' })` → có phiên riêng của **cùng tài khoản**. Mã đổi của `hdcp` không dùng được ở `league-bridge` và ngược lại.

Phần code phía app Handicap (3 bước trên) chưa làm trong PR này vì app Handicap không nằm trong repo.

## Ví dụ phản hồi (chạy thật hàm SQL trên PostgreSQL dựng từ toàn bộ migration, 01/12/2026)

`league-bridge` chỉ chuyển nguyên kết quả của hàm SQL. Mã lỗi trả HTTP 404 (`login_link`) / 400 (`sso_exchange`).

`{ "action": "login_link", "vnc": "VNC-063235" }` →
```json
{"url": "https://app.vncentre.net/vao/9k6y73cDxV-NlJWDEjnccK1v72wQJXxx", "child_name": "Nguyễn Minh An", "expires_at": "2026-12-08T14:00:13.298422+00:00", "message_vi": "VN Centre gửi anh/chị đường dẫn vào hồ sơ golf của Nguyễn Minh An: https://app.vncentre.net/vao/9k6y73cDxV-NlJWDEjnccK1v72wQJXxx\nBấm đường dẫn, rồi bấm \"Vào hồ sơ của con\". Đường dẫn dùng được 1 lần, trong 7 ngày. Lần sau anh/chị đăng nhập bằng email tại app.vncentre.net, không cần nhớ mã.", "student_code": "VNC-063235", "guardian_name": "Nguyễn Thu Hà", "guardian_phone": "+84912345678"}
```
Mã VNC không có → `{"error": "not_found"}`; hồ sơ chưa có phụ huynh → `{"error": "no_guardian"}`.

`/sso?app=league&return=https://league.vncentre.net/dang-ky` → về `https://league.vncentre.net/dang-ky?code=ZkH8f7mBPcaO0c9ZMHjAOchkpdyU2cO8`, rồi `{ "action": "sso_exchange", "code": "ZkH8f7mBPcaO0c9ZMHjAOchkpdyU2cO8" }` →
```json
{"email": "phuhuynh@example.com", "children": [{"vnc": "VNC-063235", "name": "Nguyễn Minh An", "school": null, "birth_year": 2015, "passport_url": null}], "guardian_name": "Nguyễn Thu Hà"}
```
- `passport_url` có giá trị (`https://app.vncentre.net/p/<mã sổ>`) khi con có sổ. `email` là null nếu tài khoản chưa có email đã xác thực.
- Gọi lần 2 → `{"error": "code_used"}`; quá 2 phút → `{"error": "code_expired"}`; mã sai / mã của app khác → `{"error": "invalid_code"}`.

## 2.5 Hiển thị

- Mỗi con một thẻ: tên, mã VNC, QR mã VNC. Bấm vào để mở hồ sơ.
- Không ô đăng nhập nào nhận mã VNC (kiểm thử `src/features/auth/noVncLogin.test.ts`).
- Email mã đăng nhập (Edge Function `auth-otp` và mẫu Supabase Auth trong `docs/van-hanh/mau-email-dang-nhap.md` / `scripts/auth-email-templates.mjs`) và email cấp mã của cổng Lãnh sự có thêm dòng "Đăng nhập bằng email này, không cần nhớ mã VNC".

## Kiểm thử

- `supabase/tests/076_login_without_vnc.sql`: tiêu chí 1–6 (máy chủ).
- `src/features/auth/noVncLogin.test.ts`: tiêu chí 7, phần giao diện của tiêu chí 3.

## Còn mở

- Phụ huynh vào bằng /vao rồi thêm một email đã thuộc tài khoản khác → `auth-otp` báo `email_exists`. Hai tài khoản chưa tự gộp; admin xử lý.
- Phía app giải (mục 3) và phía app Handicap (3 bước trên): Minh làm.
