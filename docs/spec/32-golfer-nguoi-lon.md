# 32 · Golfer người lớn trên Golf Passport

Bản 1 · 29/11/2026 · Người yêu cầu: Vũ Anh Long. Làm theo giai đoạn, dừng chờ xác nhận sau mỗi giai đoạn.

## Bước 0 — Hiện trạng (đọc code trên `main`, 29/11/2026)

| Câu hỏi | Hiện trạng |
|---|---|
| Người lớn đã qua bước Chào mừng thấy gì? | `auth_onboard` tạo dòng người giám hộ + hồ sơ golfer quan hệ `self` → tài khoản vào không gian **Phụ huynh** (`/app`). Trang chủ gọi `my_children()` — hàm này **không lọc quan hệ `self`**, nên hồ sơ của chính mình hiện như **một "con"**: thẻ có Level, thanh 5 giai đoạn, "Xem hồ sơ" → trang hồ sơ học viên |
| Có trang riêng cho người lớn xem chính mình chưa? | **Chưa có trang chủ riêng.** Có các mảnh rời: `/staff` (Hồ sơ của tôi — việc đã làm với VN Centre, chứng nhận, CV; spec 17), `/vnc` (mã VNC), `/app/training` (tập luyện người lớn, bật bằng `training_enabled()`), `/app/children/<hồ sơ self>` (giao diện hồ sơ học viên) |
| Hồ sơ self đã nối handicap chưa? | **Đã nối ở máy chủ:** `whs_members.student_id` → hồ sơ golfer; `whs_own_student()` = hồ sơ self; `whs_current_index(hồ sơ)` trả Handicap Index; người dùng đọc được `whs_rounds` của mình (RLS `whs_can_see_member`). Trên Golf Passport mới dùng ở mục Tập luyện (`useHandicapIndex`); chưa có chỗ xem các vòng |
| Nối tập luyện chưa? | **Đã nối:** module tập luyện người lớn dùng `training_self_student()` (cùng hồ sơ self) |
| Nối kết quả giải chưa? | **Đã nối ở máy chủ:** `tournament_results.student_id` + `league_student_profile(hồ sơ)` (người giám hộ — kể cả self — xem được); hiện ở trang hồ sơ (`/app/children/<self>`, mục Thành tích SNAG) và `/staff` |

## Giai đoạn 1 — Trang "Của tôi" (đã làm, chờ xác nhận)

Migration `supabase/migrations/20261129000001_golfer_home.sql` (một hàm đọc `my_golfer_home()`), kiểm thử `supabase/tests/072_golfer_home.sql`.

- Trang chủ `/app`: tài khoản có hồ sơ self → hiện **Của tôi**: ảnh, họ tên, mã VNC (bấm sang `/vnc`), Handicap Index hiện tại (hoặc "chưa đủ điểm: đã nộp X / Y hố" / "chưa tham gia"), số vòng đã tính, CLB, 10 vòng gần đây (sân, ngày, 18 / 9 hố, giải, tổng gậy, trạng thái xác nhận), lối sang app Handicap và hồ sơ golfer đầy đủ.
- Vừa là phụ huynh vừa là golfer: nút chuyển **Của tôi / Các con** (máy nhớ lựa chọn); "Các con" không lặp lại hồ sơ của chính mình.
- Chỉ là golfer (chưa có con): "Của tôi" + thẻ "Thêm con". Không có hồ sơ self: trang chủ như cũ.
- Máy chủ chưa có hàm (chưa chạy migration): trang chủ giữ nguyên giao diện cũ.

## Giai đoạn 2 — Tập luyện của chính mình (đã làm 29/11/2026)

`my_golfer_home()` thêm khoá `training`; thẻ **Tập luyện** trên "Của tôi":
- Level hiện tại của hồ sơ (`students.current_level_id`).
- Mục tiêu đang theo (`training_goals` active): chương trình, handicap từ → đến, số tháng, tiến độ giáo án (tuần x / y, %).
- Số buổi tập, tổng phút, buổi trong 30 ngày; 5 buổi gần đây (ngày, phút làm / phút dự kiến, ghi chú).
- Số thẻ thử thách đã đạt, 3 thẻ đạt gần đây. Lối sang `/app/training` (khi Tập luyện đang bật).

## Giai đoạn 3 — Thi đấu (đã làm 29/11/2026)

`my_golfer_home()` thêm khoá `competition`; thẻ **Thi đấu** trên "Của tôi":
- Các giải đã đi (`tournament_results` của hồ sơ, **mọi tư cách**: học viên, phụ huynh, thầy cô — trang hồ sơ học viên cũ chỉ tính học viên): giải, chặng, ngày, sân, bảng, danh hiệu, giải văn hoá, gậy so với par, điểm.
- Thứ hạng mùa SNAG Golf League (`league_standings`, khi có).
- Số vòng giải trên app Handicap (`whs_rounds.type = 'competition'`).

Kiểm thử `supabase/tests/072_golfer_home.sql` gồm cả giai đoạn 2, 3.
