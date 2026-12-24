-- 18 giải ngoài của VNC-077737 (tra ngày 24/12/2026). Chạy lại không tạo trùng.
-- Chặng 1 VGA Junior Tour 2023: nguồn ghi hạng 1 nhưng số gậy không khớp bảng kết quả → để trống hạng, chờ xác nhận.
insert into public.external_results
  (student_id, year, played_on, event_name, division, is_international, rank, award, strokes, source_name, source_url)
select public.vnc_student_id('077737'), v.*
from (values
    (2026, '2026-08-02'::date, 'Vô địch golf trẻ quốc gia 2026', null, false, 73, null, 261, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2026, '2026-07-18'::date, 'HNGA Junior Open 2026 – Leg 3', null, false, 18, null, 231, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2026, '2026-06-12'::date, 'HNGA Junior Open 2026 – Leg 2', null, false, 47, null, 267, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2026, '2026-05-08'::date, 'Vinpearl Junior Open 2026', null, false, 38, null, 253, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2025, '2025-12-26'::date, 'VGA Junior Tour 2025 – Chặng 8 Final', 'U9', false, 3, null, 153, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2025, '2025-11-08'::date, 'VGA Junior Tour 2025 – Chặng 6', 'U9', false, 3, null, 172, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2025, '2025-09-13'::date, 'VGA Junior Tour 2025 – Chặng 4', 'U8–U9', false, 2, null, 160, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2025, '2025-08-01'::date, 'HNGA Junior Open 2025', 'U10 nam', false, 5, null, 268, 'Vietnam Golf Magazine', 'https://vietnamgolfmagazine.net/vi/nguyen-trong-hoang-vo-dich-giai-1st-hnga-junior-open-championship-2025'),
    (2025, '2025-06-17'::date, 'Vietnam Junior Open 2025', 'U9', false, 3, null, 259, 'Golf Ngày Nay', 'https://golfngaynay.com/thang-ap-dao-nguyen-tuan-anh-dang-quang-vjo-2025/'),
    (2025, '2025-04-19'::date, 'VGA Junior Tour 2025 – Chặng 3', 'U9', false, 3, null, 181, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2025, '2025-02-22'::date, 'VGA Junior Tour 2025 – Chặng 1', 'U8–U9', false, 3, null, 170, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2024, '2024-12-20'::date, 'VGA Junior Tour 2024 – Chặng 10 Final', null, false, 9, null, 169, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2024, '2024-04-20'::date, 'VGA Junior Tour 2024 – Chặng 3', 'U8', false, 2, null, 165, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2023, null::date, 'Thailand Junior Development Tour – First Stage Tour 2023', 'Bảng F', true, 1, null, null, 'Vietnam Golf Magazine', 'https://vietnamgolfmagazine.net/vi/vu-khoi-golfer-6-tuoi-vo-dich-thailand-junior-first-stage-tour'),
    (2023, '2023-03-04'::date, 'VGA Junior Tour 2023 – Chặng 1', null, false, null, null, 212, 'VGA Junior', 'https://vgajunior.com/#/ranking/VGAJ0172'),
    (2022, null::date, 'Vietnam Junior Open 2022', null, false, null, 'Cúp VĐV triển vọng', null, 'Vietnam Golf Magazine', 'https://vietnamgolfmagazine.net/vi/vu-khoi-tai-nang-golf-nhi'),
    (2021, null::date, 'US Kid Little Easy Tournament 2021', 'Level 1', false, 3, null, null, 'Vietnam Golf Magazine', 'https://vietnamgolfmagazine.net/vi/vu-khoi-tai-nang-golf-nhi'),
    (2020, null::date, 'US Kid Little Easy Tournament 2020 (EPGA)', 'Level 1', false, 1, null, null, 'Vietnam Golf Magazine', 'https://vietnamgolfmagazine.net/vi/vu-khoi-tai-nang-golf-nhi')
  ) as v(year, played_on, event_name, division, is_international, rank, award, strokes, source_name, source_url)
where public.vnc_student_id('077737') is not null
on conflict do nothing;
