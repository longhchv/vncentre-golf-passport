-- CGI 05: sĩ số thực tế 35 (gồm 5 học viên đăng ký qua VGA). Checklist chuẩn bị tự tính số lượng theo sĩ số.
update public.cgi_prep_courses
   set students = 35, updated_at = now(), updated_by = 'Minh (theo anh Long)'
 where course = 'cgi05';
