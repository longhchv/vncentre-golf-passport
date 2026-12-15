-- Checklist chuẩn bị CGI 05: gắn người phụ trách theo ekip VGA (tên tạm, chờ họ tên đầy đủ và mã VNC)
--   Phạm Anh Phương: hành chính · Kim Anh: hậu cần, kế toán, tài chính
--   Đoàn Nguyễn: truyền thông, kiêm dụng cụ và sân · Hiền Nguyễn: truyền thông (quay, chụp, bài viết)
--   3 Tutor: trình chiếu, video, tài liệu giảng dạy.
with m(title, owner) as (values
  ('Backdrop CGI', 'Kim Anh (đặt in) · Đoàn Nguyễn (dựng)'),
  ('Banner CGI', 'Kim Anh (đặt in) · Đoàn Nguyễn (dựng)'),
  ('Cờ phướn (nếu cần)', 'Kim Anh (đặt in) · Đoàn Nguyễn (dựng)'),
  ('TV hoặc máy chiếu + màn chiếu', 'Kim Anh'),
  ('Laptop trình chiếu + 1 máy dự phòng', 'Tutor'),
  ('Cáp HDMI + đầu chuyển USB-C/HDMI', 'Tutor'),
  ('Ổ cắm kéo dài', 'Kim Anh'),
  ('Bút trình chiếu (clicker)', 'Tutor'),
  ('Loa + micro không dây', 'Kim Anh'),
  ('Giá flipchart', 'Kim Anh'), ('Giấy flipchart', 'Kim Anh'), ('Bút dạ nhiều màu', 'Kim Anh'),
  ('Giấy nhớ (post-it)', 'Kim Anh'), ('Băng dính giấy', 'Kim Anh'),
  ('CGI Support Pack (tài liệu phát học viên)', 'Kim Anh (đặt in)'),
  ('Bìa khoá đào tạo và cấp chứng chỉ', 'Kim Anh (đặt in)'),
  ('Phiếu đánh giá khoá học (Course Assessment)', 'Kim Anh (đặt in)'),
  ('CGI Presentation and Tutor Notes', 'Tutor'),
  ('Danh sách điểm danh 2 ngày + ký nhận', 'Phạm Anh Phương'),
  ('CGI Digital Toolkit (nếu cần in)', 'Kim Anh'),
  ('Video tổng hợp "Hướng dẫn viên Golf Cộng đồng"', 'Tutor'),
  ('Video "Huấn luyện viên Cộng đồng"', 'Tutor'),
  ('Video recap CGI 01 (VGA Media dựng)', 'Tutor'),
  ('Reel các khoá CGI trước', 'Hiền Nguyễn'),
  ('Set dụng cụ (gậy, target, cone, các loại mục tiêu)', 'Đoàn Nguyễn'),
  ('Bóng mềm / bóng tập', 'Đoàn Nguyễn'), ('Xô / rổ đựng bóng', 'Đoàn Nguyễn'),
  ('Áo bib chia đội (4 màu)', 'Đoàn Nguyễn'), ('Còi + đồng hồ bấm giờ', 'Đoàn Nguyễn'), ('Thước dây', 'Đoàn Nguyễn'),
  ('Hộp sơ cứu', 'Kim Anh'),
  ('Nước uống chai 500 ml', 'Kim Anh'), ('Thùng giữ lạnh / đá', 'Kim Anh'), ('Chỗ để xe máy, ô tô', 'Kim Anh'),
  ('Thẻ học viên + dây đeo', 'Phạm Anh Phương'), ('Thẻ Tutor / ban tổ chức', 'Phạm Anh Phương'),
  ('Bàn đăng ký + bút ký', 'Phạm Anh Phương'), ('Phương án khi mưa (phòng trong nhà)', 'Kim Anh'),
  ('Người chụp ảnh / quay video', 'Hiền Nguyễn · Đoàn Nguyễn'),
  ('Gửi checklist chuẩn bị cho học viên', 'Phạm Anh Phương'))
update public.cgi_prep_items i set owner = m.owner, updated_at = now(), updated_by = 'Ekip VGA (gắn sẵn)'
  from m where i.course = 'cgi05' and i.title = m.title and coalesce(i.owner, '') = '';

insert into public.cgi_prep_items (course, sort, grp, title, q16, q32, unit, days_before, spec, owner, updated_by)
select 'cgi05', s, g, t, 1, 1, u, d, sp, o, 'Ekip VGA (gắn sẵn)'
  from (values
    (1000, 'Truyền thông', 'Bài đăng thông báo khoá học', 'bài', 3, 'Fanpage VGA, VN Centre; ảnh từ các khoá trước', 'Hiền Nguyễn'),
    (1010, 'Truyền thông', 'Bài và ảnh trong 2 ngày học', 'bài', 0, 'Đăng trong ngày, ảnh chụp bằng điện thoại', 'Hiền Nguyễn'),
    (1020, 'Sau khoá', 'Bài tổng kết + video tổng kết', 'bộ', -3, 'Hạn sau khai giảng 3 ngày', 'Hiền Nguyễn · Đoàn Nguyễn'),
    (1030, 'Sau khoá', 'Hồ sơ đề nghị cấp chứng nhận', 'bộ', -7, 'Danh sách hoàn thành khoá, phiếu đánh giá', 'Phạm Anh Phương'),
    (1040, 'Sau khoá', 'Thanh quyết toán chi phí khoá học', 'lần', -7, 'Hoá đơn, chứng từ in ấn, thuê thiết bị, nước uống', 'Kim Anh')
  ) v(s, g, t, u, d, sp, o)
 where exists (select 1 from public.cgi_prep_courses where course = 'cgi05')
   and not exists (select 1 from public.cgi_prep_items x where x.course = 'cgi05' and x.title = v.t);
