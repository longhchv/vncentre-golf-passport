-- 10 mã suất miễn phí để chạy thử khoá CGI 05 (TEST01…TEST10, mỗi mã 1 suất). Xoá sau khi thử xong.
insert into public.cgi_foc_codes (code, course, school, seats, contact)
select 'TEST' || lpad(i::text, 2, '0'), 'cgi05', 'Mã thử nghiệm ' || lpad(i::text, 2, '0') || ' (xoá sau)', 1, 'Chạy thử'
  from generate_series(1, 10) i
on conflict (code) do nothing;
