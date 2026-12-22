-- Dọn dữ liệu chạy thử khoá CGI 05: huỷ (mềm) lượt đăng ký thử có đánh dấu [VSC-STU], gỡ và xoá 10 mã TEST01…TEST10.
update public.cgi_teacher_regs
   set status = 'cancelled', updated_at = now()
 where course = 'cgi05' and status <> 'cancelled' and full_name like '%[VSC-STU]%';
update public.cgi_teacher_regs set foc_code = null, foc_status = null
 where foc_code ~ '^TEST[0-9]{2}$';
delete from public.cgi_foc_codes where code ~ '^TEST[0-9]{2}$' and course = 'cgi05';
