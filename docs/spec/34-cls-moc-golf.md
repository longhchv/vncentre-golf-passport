# 34 · Trả "mốc golf" cho web "Lãnh sự – Hành trình ký ức"

Bản 1 · 29/11/2026 · Người yêu cầu: Vũ Anh Long · Người soạn: Minh (Claude).

## Mục tiêu

Web **cls.vncentre.net** có khung "Dòng thời gian cuộc đời" cho từng nhân vật (cán bộ, hưu trí Cục Lãnh sự). Bác nào có **mã VNC** và có chơi golf thì các mốc golf đã được xác nhận trên Golf Passport (giải đấu, chứng chỉ, lên level, khoá học, sự kiện) **tự hiện thành mốc** trên hồ sơ bên web Lãnh sự, nguồn ghi "Golf Passport – VN Centre". Không ai phải nhập lại.

Spec 33 đã có cổng `cls-bridge` (cấp mã VNC). Spec này thêm việc thứ hai cho cùng cổng, **chỉ đọc**.

## Thành phần (PR này)

| Thành phần | Nội dung |
|---|---|
| Migration `20261129200001_cls_timeline.sql` | Hàm `cls_timeline(p jsonb)`, `security definer`, chỉ `service_role` gọi được. Không thêm bảng. |
| Edge Function `cls-bridge` | Thêm `{ action: 'timeline', people: [{ code, full_name }] }` (tối đa 100 người mỗi lần), cùng khoá `X-CLS-Key` = `CLS_API_KEY`. |
| Kiểm thử `supabase/tests/074_cls_timeline.sql` | 7 tình huống: trả đủ mốc, lọc chứng chỉ thu hồi và khoá chưa duyệt, ẩn tên trên bảng giải, sai tên, hồ sơ trẻ em, không có mã, quyền gọi hàm. |

## Trả về những gì

| Nguồn trên Golf Passport | Điều kiện | Loại mốc bên Lãnh sự |
|---|---|---|
| `tournament_results` + `tournaments` + `tournament_series` | giải chưa xoá; **không** trả khi học viên bật `league_name_hidden` | Giải đấu (tên giải – chặng, ngày, sân, thứ hạng, điểm so với par) |
| `certificates` | `status = 'valid'` | Học tập (chứng chỉ giải đấu → Giải đấu) |
| `level_records` | `completed` + `approved` + có ngày | Học tập ("Hoàn thành Level N – …") |
| `course_history` | `approved`, chưa xoá | Học tập (năm lấy từ năm học) |
| `event_participations` + `events` | `completion_status = 'completed'` | Chương trình, sự kiện |

Mỗi mốc có `ref` cố định (`tr:<id>`, `ce:<id>`, `lv:<id>`, `ch:<id>`, `ev:<id>`) để web Lãnh sự chạy lại nhiều lần không bị trùng.

## Giới hạn để không lộ dữ liệu người khác

1. **Chỉ hồ sơ người lớn tự chơi**: phải có liên kết `student_guardians.relationship = 'self'` còn hiệu lực. Hồ sơ trẻ em không bao giờ được trả (`status = 'not_adult'`).
2. **Họ tên phải khớp** (so bằng `normalize_name`: bỏ dấu, bỏ khoảng trắng thừa). Gõ nhầm mã VNC của người khác → `name_mismatch`, không trả gì.
3. Chỉ dữ liệu đã duyệt / đã hoàn thành.
4. Hồ sơ đã gộp: theo về hồ sơ còn lại.

## Phía web Lãnh sự (Minh đã làm, chạy khi có khoá)

- Worker `cls-api`: hàm `golfSync`, nút **"⛳ Lấy mốc từ Golf Passport"** ở trang duyệt → Nhân vật, và lịch chạy tự động nếu đặt Cron Trigger.
- Mốc golf vào thẳng hồ sơ (nguồn "hệ thống", độ tin cậy "Đã xác nhận"). Chạy lại: thêm mốc mới, cập nhật chữ, bỏ mốc Golf Passport không còn trả về; **không đổi** chế độ hiển thị Ban biên tập đã chọn.
- Một mã VNC gắn cho hai hồ sơ bên Lãnh sự → không lấy, báo để Ban biên tập sửa.

## Việc cần làm trên máy anh Long (Claude Code)

1. Áp migration + triển khai function như spec 33 (`supabase functions deploy cls-bridge`). Nếu spec 33 chưa áp thì áp cả hai cùng lúc.
2. `npm run test:db` (có `073`, `074`). Minh đã chạy `073` và `074` trên Postgres 16 dựng từ toàn bộ 104 migration của repo (có giả lập schema `auth`, `storage`, `cron`): **cả hai đạt**. Vẫn cần chạy lại trên staging thật.
3. Cho Worker `cls-api`: biến `GP_BRIDGE_URL = https://<project>.supabase.co/functions/v1/cls-bridge`, secret `GP_BRIDGE_KEY` = cùng giá trị `CLS_API_KEY`.
4. (Tuỳ chọn) Cloudflare → Worker `cls-api` → Settings → Triggers → Cron, ví dụ `0 20 * * *` (3 giờ sáng giờ Việt Nam) để tự lấy mỗi ngày.
