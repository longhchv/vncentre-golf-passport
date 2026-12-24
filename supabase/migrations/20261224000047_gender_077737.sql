-- Anh Long xác nhận 24/12/2026: ghi giới tính nam cho VNC-077737 (để tính khoảng cách bài tập theo tuổi). Chỉ ghi khi ô đang trống.
do $$
declare n int;
begin
  update public.students set gender = 'male' where id = public.vnc_student_id('077737') and gender is null;
  get diagnostics n = row_count;
  raise notice 'Đã ghi giới tính: % hồ sơ', n;
end $$;
