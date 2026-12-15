# 39 · cgi.vncentre.net: checklist chuẩn bị khoá CGI cho National Tutor

**Mục tiêu:** 3 National CGI Tutor dùng chung một checklist chuẩn bị khoá ngay trong tài khoản đăng nhập trên cgi.vncentre.net.

## Dữ liệu
- `app_settings 'cgi_tutor.codes'`: mã VNC được dùng (đợt đầu VNC-001492; thêm mã anh Khang, anh Ngọc khi có).
- `app_settings 'cgi_tutor.prep_template'`: mẫu 40 hạng mục, 7 nhóm (nhận diện, trình chiếu, flipchart & VPP, tài liệu in, video, dụng cụ thực hành, hậu cần), số lượng cho lớp 16 và 32 (dụng cụ thực hành: lớp 16 dùng 4 set gậy kèm target, cone, các loại mục tiêu; lớp 32 nhân đôi), số ngày chuẩn bị trước.
- `cgi_prep_courses` (khoá, nhãn, ngày khai giảng, số học viên) và `cgi_prep_items` (hạng mục của từng khoá: trạng thái todo/doing/done/skip, người phụ trách, ghi chú, người sửa cuối). Không mở đọc/ghi trực tiếp, chỉ qua hàm.

## Hàm (chỉ Tutor)
- `cgi_tutor_prep(course, label)`: mở khoá; khoá chưa có thì tạo và sao từ mẫu. Trả về danh sách khoá, thông tin khoá, hạng mục.
- `cgi_tutor_prep_course_set(course, {label, start_date, students})`
- `cgi_tutor_prep_item_set(id, {status, owner, note, grp, title, q16, q32, unit, days_before, spec})`
- `cgi_tutor_prep_item_add(course, {...})`, `cgi_tutor_prep_item_delete(id)`

## Trang
Trong khu tài liệu Tutor: chọn khoá / thêm khoá, số học viên 16–32, ngày khai giảng, thanh tiến độ, hạng mục theo nhóm (số lượng cần theo sĩ số, hạn chót = khai giảng − số ngày, quá hạn tô đỏ), đổi trạng thái, người phụ trách, ghi chú; mục "Học viên chuẩn bị" có nút chép để gửi Zalo.
