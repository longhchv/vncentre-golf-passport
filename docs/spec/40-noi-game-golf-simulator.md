# 40 · Nối game VN Centre Golf Simulator và Hiệp sĩ Golf với mã VNC

**Mục tiêu:** nhân vật, kỷ lục và số liệu tập trong game đi theo mã VNC của con sang mọi máy. Bố mẹ và thầy cô dạy lớp xem được. Mã game nằm ở kho `santap-ios` (`web-src/gp.js`).

## Quy tắc
1. Game không bao giờ hỏi mật khẩu. Máy chơi hiện mã 8 ký tự và QR, bố mẹ (hoặc học viên có tài khoản riêng) mở `/noi-game?ma=…`, đăng nhập, chọn con, bấm Đồng ý nối. Mã dùng một lần và có hạn.
2. Mỗi máy nhận một khoá riêng, chỉ đọc và ghi dữ liệu game của đúng một học viên. Máy chủ chỉ lưu mã băm sha256. Bố mẹ ngắt từng máy ở `/noi-game`.
3. Cấp độ và điểm trong game **không** ghi vào level, điểm thưởng hay hạng của Golf Passport.
4. Bảng lớp xếp theo tên, không xếp hạng các con.
5. Chơi nhiều bạn trên một máy thì không ghi số liệu cho riêng ai.
6. Mã khoá phụ huynh trong game, nhật ký cú đánh chi tiết và ván đang dở chỉ nằm trên máy, không gửi lên.

## Dữ liệu (migration `20261230000042_game_sync.sql`)
`game_link_codes`, `game_devices`, `game_saves` (nhân vật `knight`, thú mầm non `pets`, có số bản `rev`), `game_records`, `game_days`, `game_profiles`. Bật RLS, không mở bảng nào, chỉ đi qua hàm.

Hai máy cùng ghi: máy gửi kèm số bản đang có. Trùng thì lưu, lệch thì máy chủ trả bản mới, máy gộp (không mất vật phẩm, thú, sao, kinh nghiệm) rồi gửi lại. Số cú mỗi ngày lưu riêng từng máy rồi cộng, nên gửi lại không bị cộng đôi.

## Cổng cho game
Edge Function `game-bridge` (không cần JWT): `start`, `poll`, `sync`, `unlink`. Mô tả ở đầu file.

## Trang
- `/noi-game`: nối máy, xem số liệu 7 ngày, ngắt máy. Có lối vào ở trang chủ phụ huynh.
- `/coach/classes/:classId/game`: số liệu cả lớp cho thầy cô dạy lớp và quản trị.

## Buổi tập Driving Range (migration `20261231000043_game_range.sql`)
App tự tóm tắt mỗi buổi thành từng dòng: ngày, thiết bị đo, loại bóng, gậy, khoảng cách mục tiêu, số cú, số cú vào, carry, lệch, tốc độ, giờ bắt đầu và kết thúc. Gửi số cộng dồn của từng máy nên gửi lại không cộng đôi; xoá cú trong app thì dòng giảm theo. Không lưu từng cú, không lưu cú thử. Một cú là vào khi rơi cách mục tiêu không quá 8% khoảng cách, ít nhất 3 yd.

- Edge Function: `sync` nhận thêm `range` và `pull`, trả `range.rows` là buổi tập ghi từ máy khác.
- `/noi-game/buoi-tap/:studentId`: bố mẹ, học viên và thầy cô có quyền xem lớp của học viên. Lối vào ở `/noi-game` và bảng kết quả lớp.

- Trang Phân tích thành tích đọc cùng dữ liệu này (`src/features/sg/range.ts`): bài tập hôm nay theo nhóm cú mất nhiều gậy, tự tích khi đủ số quả, và bảng carry sân tập cạnh cự ly GPS trên sân. Chỉ tính cú máy đo, bóng golf.

- App gửi `plan: 1` khi `sync` thì nhận bài tập hôm nay (`plan`): hàm SQL `sg_plan_data` lấy 5 vòng gần nhất và buổi tập, `_shared/sg-plan.js` (dựng từ `src/features/sg/plan.ts` bằng `npm run sg-plan`) giao bài. Theo công tắc `sg.visibility`; chưa mở cho hồ sơ thì `plan` là null. App cất bài trên máy để xem khi mất mạng.

- Thử thách tháng: mỗi tháng một bài 12 cú chung, điểm cao nhất ghi vào `game_records` (`rg`, `mYYYY-MM`). Khi app xin `plan` thì nhận thêm `board` từ hàm `sg_range_board` (migration `20270101000048`): mười bạn đầu cùng nhóm level, chỉ biệt danh và điểm. Theo cùng công tắc `sg.visibility`. Đây là bảng tự nguyện trong game, không thay quy tắc 4 về bảng lớp.

## Kiểm thử
`supabase/tests/080_game_sync.sql`, `supabase/tests/089_game_range.sql`, `supabase/tests/092_range_board.sql`, `src/features/game/gameCode.test.ts`, và `tools/test_app_dongbo.py` ở kho game (chạy cả hai game với hàm SQL thật).
