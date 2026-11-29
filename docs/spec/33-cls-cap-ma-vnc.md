# 33 · Cấp mã VNC cho nhân vật web "Lãnh sự – Hành trình ký ức"

Bản 1 · 29/11/2026 · Người yêu cầu: Vũ Anh Long · Người soạn: Minh (Claude).

## Mục tiêu

Web **cls.vncentre.net** (Cloudflare Pages + Worker `cls-api`, D1 riêng) lập hồ sơ "bảng vàng" cho cán bộ, hưu trí Cục Lãnh sự. Các bác hoặc con cháu gửi hồ sơ **không cần đăng nhập**, chỉ để lại SĐT/Zalo hoặc email. Khi Ban biên tập duyệt, mỗi hồ sơ được **cấp một mã VNC** để càng nhiều người có mã VNC càng tốt; mã gắn vào hồ sơ bên web Lãnh sự và gửi qua email kèm đường dẫn hồ sơ.

## Thành phần (PR này)

| Thành phần | Nội dung |
|---|---|
| Migration `20261129100001_cls_bridge.sql` | Bảng `cls_issue_log` (mỗi hồ sơ bên Lãnh sự ↔ một hồ sơ golfer); hàm `cls_issue_person(p jsonb)` chỉ `service_role`; thay thân `auth_onboard` thêm bước **nhận hồ sơ lập sẵn**. |
| Edge Function `cls-bridge` | Header `X-CLS-Key` = secret `CLS_API_KEY` (≥ 32 ký tự). `{action:'issue', cls_person_id, full_name, contact, birth_year?, decision?, notify?}`. Gửi email Brevo khi cấp mới / dùng lại. |
| `config.toml` | `[functions.cls-bridge] verify_jwt = false` (giống `league-bridge`). |
| Kiểm thử `supabase/tests/073_cls_bridge.sql` | 8 tình huống (cấp mới, gọi lại, dùng lại theo liên hệ, 2 kiểu nghi trùng, chọn tạo mới, liên hệ sai, nhận hồ sơ khi đăng nhập, quyền). |

## Quy tắc ghép (giống `crew_import`, spec 11)

1. Chuẩn hoá liên hệ bằng `crew_parse_contact` (email chữ thường; SĐT → `+84…`).
2. Tìm người giám hộ theo liên hệ (ưu tiên dòng có tài khoản), rồi `profiles`.
3. Có hồ sơ `self` cùng liên hệ và **cùng tên** → dùng lại (`reuse`). Khác tên → `suspect / contact_other_name`, không tạo.
4. Chưa có: nếu đã có hồ sơ **cùng tên, khác liên hệ** → `suspect / same_name_other_contact` kèm danh sách; Ban biên tập chọn (`decision = '<student_id>'` hoặc `'new'`).
5. Tạo mới: dòng người giám hộ (tên, SĐT hoặc email, `user_id` = tài khoản nếu đã có) + hồ sơ golfer `verified`, `birth_year`, `self_reported.source = 'cls'` + liên kết `self`, `linked_via = 'admin'`. Mã VNC lấy theo mặc định `next_student_code()`.
6. Gọi lại cùng `cls_person_id` → trả mã đã cấp (`action = 'already'`), không gửi lại email.

## Nhận hồ sơ khi đăng nhập lần đầu (thay đổi `auth_onboard`)

Trước đây tài khoản mới luôn tạo hồ sơ `self` mới ở bước Chào mừng → người đã được cấp mã sẵn (Lãnh sự, cả nhân sự `crew_import`) sẽ bị **trùng hồ sơ, hai mã**.

Thêm: nếu tài khoản **chưa có dòng người giám hộ** và có dòng người giám hộ **chưa nối tài khoản** (`user_id is null`) trùng **SĐT hoặc email của profiles** (đã xác thực qua Supabase Auth) mà có hồ sơ `self` → nối dòng đó vào tài khoản, dùng hồ sơ đó, **giữ nguyên mã VNC**. Kết quả `auth_onboard` thêm `claimed: true`.

Cần người duyệt kiểm tra kỹ: chỉ dựa vào email/SĐT **đã xác thực**. Nếu dự án cho phép đăng ký email chưa xác nhận mà vẫn vào được bước Chào mừng thì phải thêm điều kiện `auth.users.email_confirmed_at is not null` trước khi nhận.

## Việc cần làm trên máy anh Long (Claude Code)

1. Đọc PR, chạy `npm run test:db` (có `073_cls_bridge.sql`). **Minh chưa chạy được kiểm thử này** (máy của Minh không có Postgres/Supabase).
2. Áp migration lên Supabase như các đợt trước; triển khai function: `supabase functions deploy cls-bridge`.
3. Đặt secret: `supabase secrets set CLS_API_KEY=<chuỗi ngẫu nhiên ≥ 32 ký tự>` (BREVO_API_KEY, EMAIL_FROM dùng chung đã có).
4. Đưa cùng chuỗi đó + URL `https://<project>.supabase.co/functions/v1/cls-bridge` cho Worker `cls-api` (biến `GP_BRIDGE_URL`, secret `GP_BRIDGE_KEY`) — Minh làm phần Worker.

## Phía web Lãnh sự (Minh làm sau khi PR được áp)

- Trang duyệt `/duyet` → Nhân vật → hồ sơ: nút **"Cấp mã VNC"** (dùng liên hệ gia đình đã lưu, chọn khi nghi trùng) và tuỳ chọn **gửi email**.
- Duyệt hồ sơ gia đình gửi lên: có ô "Cấp mã VNC và gửi email ngay".
- Mã lưu vào `persons.vnc_code`; không hiện công khai trên bảng vàng.
- Zalo: Golf Passport chưa nối Zalo ZNS → tạm thời Ban biên tập nhắn tay (trang duyệt hiện sẵn nội dung để chép).
