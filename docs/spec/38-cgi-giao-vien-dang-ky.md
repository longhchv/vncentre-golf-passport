# 38 · cgi.vncentre.net: link đăng ký riêng cho giáo viên khoá CGI ở trường

**Mục tiêu:** thầy cô học khoá CGI tại trường (đợt đầu: CGI 05, 19–20/12/2026, Trường Tiểu học Kim Liên A) đăng ký qua một link riêng, không công khai trên trang. Đăng ký xong có ngay mã VNC để đăng nhập, và có khu "Tài khoản của tôi" trên cgi.vncentre.net.

## Luồng
1. Link `https://cgi.vncentre.net/giao-vien/?k=<mã mời>` → trang gọi `cgi_teacher_check(k)` (anon) để biết link đúng, hiện tên khoá.
2. Thầy cô bấm "Đăng ký / Đăng nhập Golf Passport" → `app.vncentre.net/sso?app=cgi&return=…/giao-vien/?k=…` (spec 37). Tài khoản mới đăng ký xong được đưa về đúng trang (ResumeSso).
3. Điền form → `cgi_teacher_register(k, payload)`. Nếu tài khoản chưa có mã VNC, hàm gọi `auth_onboard(họ tên, năm sinh, 'adult')` để cấp mã ngay.
4. `cgi_teacher_me()` trả về mã VNC, các lần đăng ký, chứng nhận (khi đã cấp) và danh sách tài liệu (chỉ khi đã đăng ký ít nhất một khoá).

## Form
Họ và tên · Giới tính · Năm sinh (cần để cấp mã VNC) · Điện thoại · Email · Địa chỉ · Trường / đơn vị công tác · Tổ công tác / chuyên ngành · Giáo viên chủ nhiệm lớp (không bắt buộc) · Số CCCD/Hộ chiếu (không bắt buộc) · Đồng ý cho dùng hình ảnh.

## Dữ liệu
- `cgi_teacher_regs`: một dòng mỗi tài khoản mỗi khoá; chỉ chính chủ và admin đọc; ghi qua hàm.
- `app_settings.cgi_teacher.invites`: danh sách mã mời dạng **băm SHA-256** (kho mã công khai không lộ mã), khoá học, nhãn, còn dùng.
  Thêm khoá mới: thêm phần tử `{hash, course, label, active}`; khoá link: `active=false`.
- `app_settings.cgi_teacher.files`: tài liệu cho giáo viên (nhóm, tên, loại, link xem, link tải). Tài liệu nằm trong thư mục Drive
  "TÀI LIỆU GIÁO VIÊN CGI" (chia sẻ qua link); link chỉ trả cho tài khoản đã đăng ký, không nằm trong mã nguồn trang.
  Slide và ghi chú Tutor không nằm trong danh sách này (chỉ 3 National Tutor).

## Quản trị
- `cgi_teacher_admin_list(course)`: danh sách đăng ký kèm mã VNC.
- `cgi_teacher_admin_set(id, status, cert_url)`: `certified` + link chứng nhận → chứng nhận hiện trong tài khoản thầy cô; `cancelled` để huỷ.

## Triển khai
Gộp nhánh → Actions "Áp lên Supabase" (migrations = true, không cần functions).
