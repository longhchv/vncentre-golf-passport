# 16 – Giao việc: đăng nhập không cần nhớ mã VNC (email + đường dẫn qua Zalo)

**Người giao:** Minh (R&D) · **Người duyệt:** anh Long · **Ngày:** 01/12/2026
**Repo:** `longhchv/vncentre-golf-passport` · **Người làm:** Claude Code
**Liên quan:** đăng nhập nhanh hiện có (`src/features/auth/QuickSignIn.tsx`: email OTP + Google/Apple/Facebook), nhận hồ sơ (`20260925000005_step10_invites_claim.sql`), tìm con (`20260926000001_step11_find_child_guardians_students.sql`), PR #56 (link bị Zalo/Messenger mở trước), bản 15 (lệnh `profile`).

---

## 1. Vấn đề và nguyên tắc

Phụ huynh và các bạn **không nhớ mã VNC**, nên không vào được Golf Passport, app giải, app Handicap.

**Nguyên tắc đã chốt (anh Long, 01/12/2026):**
- Người dùng **không bao giờ phải gõ mã VNC** để đăng nhập. Mã VNC chỉ hiển thị (thẻ, QR, hồ sơ).
- Đăng nhập ở **một nơi**: app.vncentre.net, bằng **email + mã OTP** (Brevo đã có) hoặc Google/Apple/Facebook.
- **Chưa làm OTP SMS/Zalo.** Thay bằng **đường dẫn đăng nhập gửi qua Zalo** do BTC/admin gửi.
- Một phụ huynh thấy **tất cả các con**; các trang khác dùng chung đăng nhập này.

## 2. Việc cần làm

### 2.1. Tự nhận con theo email đã xác thực
- Sau khi đăng nhập bằng email OTP (hoặc Google/Apple có email đã xác thực), tìm các dòng `guardians` có **cùng email**, chưa gắn `user_id` (đơn đăng ký giải SNAG, sự kiện, trại hè… đều đã lưu email phụ huynh).
- Hiện màn **"Đây có phải các con của anh/chị?"** với tên viết tắt + năm sinh + nơi đăng ký. Phụ huynh tick xác nhận → gắn `guardians.user_id`, các con hiện ngay ở trang phụ huynh.
- So email **không phân biệt hoa thường, bỏ khoảng trắng**. Email phải đã xác thực, không nhận email chưa xác thực.
- Ghi nhật ký mỗi lần tự nhận (ai, lúc nào, hồ sơ nào).

### 2.2. "Tìm lại hồ sơ của con" (khi khác email hoặc chỉ có SĐT)
- Trên trang đăng nhập/trang phụ huynh: nút **"Tìm lại hồ sơ của con"** → nhập **tên con + năm sinh + SĐT đã đăng ký**.
- Khớp thì **không hiện kết quả ngay**: tạo yêu cầu liên kết theo luồng tìm con đã có (step 11) để admin duyệt, kèm thông báo cho phụ huynh "đang chờ VN Centre xác nhận".
- Giới hạn số lần thử theo IP và tài khoản như `league_lookup`.

### 2.3. Đường dẫn đăng nhập gửi qua Zalo
- Admin/BTC bấm **"Tạo đường dẫn đăng nhập"** trên hồ sơ học viên (admin) → được đường dẫn dạng `https://app.vncentre.net/vao/<mã ngẫu nhiên>` để dán vào Zalo.
- Thêm lệnh `login_link` vào `league-bridge` (gửi `vnc`, trả đường dẫn) để app giải tạo được từ màn Đăng ký.
- **Quan trọng (bài học PR #56):** Zalo/Messenger tự mở trước đường dẫn để tạo xem trước. Trang `/vao/…` **không được tự đăng nhập khi tải trang**; phải có nút **"Vào hồ sơ của con"** bấm mới dùng mã.
- Mã dùng **1 lần**, hết hạn sau **7 ngày**; dùng xong thì phụ huynh ở trạng thái đăng nhập, gắn với các con của hồ sơ đó. Lần sau đăng nhập lại bằng email OTP.
- Khi dùng đường dẫn, nếu tài khoản chưa có email thì mời **thêm email** để lần sau tự đăng nhập được.

### 2.4. "Đăng nhập bằng VN Centre" cho các trang khác
- Trang `https://app.vncentre.net/sso?app=<tên>&return=<địa chỉ>`: nếu chưa đăng nhập thì hiện đăng nhập; xong thì quay về `return` kèm **mã đổi một lần** (hết hạn 2 phút).
- Chỉ chấp nhận `return` thuộc danh sách cho phép: `league.vncentre.net`, `hdcp.vncentre.net` (thêm sau qua cài đặt).
- Thêm lệnh `sso_exchange` vào `league-bridge`: Worker app giải gửi mã đổi → nhận `{ guardian_name, email, children: [{ vnc, name, birth_year, school, passport_url }] }`.
- App Handicap dùng chung máy chủ: Claude Code chọn cách hợp lý nhất (dùng chung phiên hoặc cùng luồng trên), ghi rõ trong PR.

### 2.5. Hiển thị
- Trang phụ huynh: mỗi con một thẻ (tên, mã VNC, QR); bấm vào hồ sơ. Không có ô nào yêu cầu nhập mã VNC để đăng nhập.
- Các thông báo/email gửi phụ huynh ghi rõ: "Đăng nhập bằng email này, không cần nhớ mã".

## 3. Phía app giải (Minh làm, sau khi bản này xong)
- Form đăng ký: nút **"Đăng nhập bằng VN Centre"** → quay về với danh sách con → tick con, chọn chặng; bỏ bước bắt nhập mã VNC/mã sổ (vẫn giữ làm cách phụ).
- Màn Đăng ký của BTC: nút **"Gửi đường dẫn đăng nhập qua Zalo"** cho từng đơn (gọi `login_link`, chép đường dẫn + lời nhắn).
- "Trang của con" vẫn dùng đường dẫn riêng như hiện nay, thêm nút "Đăng nhập bằng VN Centre".

## 4. Tiêu chí kiểm tra
1. Email đã có trong `guardians` → đăng nhập OTP xong thấy màn xác nhận con, xác nhận thì con hiện ở trang phụ huynh.
2. Email chưa xác thực → không tự nhận con.
3. Đường dẫn `/vao/…`: tải trang không dùng mất mã; bấm nút mới đăng nhập; dùng lần 2 hoặc quá 7 ngày → báo hết hạn, gợi ý đăng nhập bằng email.
4. `sso` với `return` ngoài danh sách cho phép → từ chối.
5. Mã đổi `sso_exchange` dùng lần 2 hoặc quá 2 phút → lỗi.
6. "Tìm lại hồ sơ" khớp → tạo yêu cầu chờ duyệt, không lộ thông tin con trước khi admin duyệt; thử sai quá số lần → bị chặn tạm.
7. Không màn hình đăng nhập nào yêu cầu nhập mã VNC.

## 5. Bàn giao
- PR vào `main`; deploy lại `league-bridge`; gửi Minh ví dụ phản hồi `sso_exchange` và `login_link` để nối app giải.

**Để sau:** OTP qua SMS/Zalo (Zalo OA/ZNS); tài khoản phụ cho VĐV từ 10 tuổi.
