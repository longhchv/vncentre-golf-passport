-- Theo anh Long (18/12): Trung Tự 5, Kim Liên A 10, Kim Liên 5, Văn Miếu 5, Khương Thượng 3, Tô Vĩnh Diện 3, Tô Vĩnh Diện – Cát Linh 3.
-- Thầy cô ghi trường Trung Tự / Cát Linh được chuyển sang đúng mã (kể cả khi đã nhập nhầm mã trường khác) và được duyệt.
insert into public.cgi_foc_codes (code, course, school, seats, contact) values
  ('TT5', 'cgi05', 'TH Trung Tự', 5, 'Anh Long'),
  ('TVDCL3', 'cgi05', 'TH Tô Vĩnh Diện – Cát Linh', 3, 'Đầu mối chung (Tô Vĩnh Diện)')
on conflict (code) do update set seats = excluded.seats, school = excluded.school, active = true;
update public.cgi_foc_codes set active = false, seats = 0 where code = 'TT1';
update public.cgi_foc_codes set seats = 10 where code = 'KLA10';
update public.cgi_foc_codes set seats = 3 where code = 'TVD2';
update public.cgi_foc_codes set seats = 3 where code = 'KT5';

update public.cgi_teacher_regs set foc_code = 'TT5', foc_status = 'granted', updated_at = now()
 where course = 'cgi05' and status <> 'cancelled'
   and lower(extensions.unaccent(translate(coalesce(school, ''), 'đĐ', 'dD'))) like '%trung tu%';
update public.cgi_teacher_regs set foc_code = 'TVDCL3', foc_status = 'granted', updated_at = now()
 where course = 'cgi05' and status <> 'cancelled'
   and lower(extensions.unaccent(translate(coalesce(school, ''), 'đĐ', 'dD'))) like '%cat linh%';
