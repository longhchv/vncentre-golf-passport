-- 1) TH Kim Liên A thêm 2 suất (10 -> 12), duyệt 2 thầy cô đang chờ. Mã giữ nguyên KLA10.
update public.cgi_foc_codes set seats = 12 where code = 'KLA10';
update public.cgi_teacher_regs set foc_status = 'granted', updated_at = now()
 where course = 'cgi05' and foc_code = 'KLA10' and foc_status = 'waitlist' and status <> 'cancelled';

-- 2) TH Trung Tự: anh Long quên gửi mã. Tạo mã cho trường, gán và duyệt cho các thầy cô đã ghi trường Trung Tự mà chưa có mã.
do $$
declare n int; v_code text;
begin
  select count(*) into n from public.cgi_teacher_regs
   where course = 'cgi05' and foc_code is null and status <> 'cancelled'
     and lower(extensions.unaccent(translate(coalesce(school, ''), 'đĐ', 'dD'))) like '%trung tu%';
  v_code := 'TT' || greatest(n, 1);
  insert into public.cgi_foc_codes (code, course, school, seats, contact)
  values (v_code, 'cgi05', 'TH Trung Tự', greatest(n, 1), 'Anh Long (bổ sung sau)')
  on conflict (code) do nothing;
  update public.cgi_teacher_regs set foc_code = v_code, foc_status = 'granted', updated_at = now()
   where course = 'cgi05' and foc_code is null and status <> 'cancelled'
     and lower(extensions.unaccent(translate(coalesce(school, ''), 'đĐ', 'dD'))) like '%trung tu%';
  raise notice 'Trung Tự: % người, mã %', n, v_code;
end $$;
