# 37 · Kết nối phụ huynh CLB trường học — kích hoạt rút gọn, Xem cùng con, Kho quà

Bản 1 · 11/12/2026 · Người soạn: Minh · Chủ sản phẩm duyệt: Vũ Anh Long
**Mốc chạy thật: thứ Sáu 18/12/2026 · Lớp: CLB Golf Vinschool Harmony (5 bạn)**

> Quy ước đánh số riêng của file này: việc đánh **KP1, KP2…**, quy tắc đánh **KP-R1, KP-R2…**. Không trộn với các dãy đã có (BH, E, G, CT, L…). Không đổi số đã phát.
>
> Mọi quyết định trong file này anh Long đã chốt qua cuộc gọi ngày 11/12/2026, trừ chỗ ghi **(ĐX)** là Minh đề xuất.

---

## 1. Vấn đề

Mọi khó khăn của CLB trường học đều xuất phát từ một chỗ: **VN Centre không có kết nối trực tiếp với phụ huynh, chỉ đi qua nhà trường.** Hệ quả:

- HLV bấm "Gửi tóm tắt cho phụ huynh" (spec 31 việc 7) nhưng phụ huynh chưa liên kết tài khoản thì không ai nhận được.
- Ví điểm, cửa hàng quà phía phụ huynh đã có (spec 19) nhưng không ai vào được.
- HLV không biết phụ huynh nào đã xem, chưa xem.
- Phụ huynh muốn xem ảnh và điểm của con sau từng buổi.

Luồng kích hoạt hiện tại cũng đang làm rơi người dùng. Đi thử từ lúc quét mã `/c/<mã>` đến lúc thấy hồ sơ con mất khoảng **8 màn hình**:

1. Chọn "Đăng ký và kích hoạt" hay "Tôi đã có tài khoản"
2. SĐT + email
3. Nhập mã OTP
4. Họ tên + mật khẩu
5. Câu hỏi xác minh — **luôn hiện**, vì `is_trusted_for_student` chỉ tin khi SĐT đã xác thực, mà OTP đang đi qua email nên SĐT không bao giờ được xác thực. Hồ sơ HLV tạo trên lớp thường không có ngày sinh → app hỏi **gõ đúng họ tên con**, sai dấu là bị khoá.
6. Quan hệ với con
7. Đồng ý điều khoản
8. Thông tin con

Ngoài ra còn hai điểm gây rối:

- **Hai loại mã QR** (`/p/<mã sổ>` trên sổ Passport và `/c/<mã kích hoạt>`). Sổ chưa gán vào hồ sơ mà phụ huynh quét thì sinh **hồ sơ mới trùng** với hồ sơ HLV đã tạo (luồng B) → điểm của con không hiện.
- Phụ huynh quét bằng **Zalo** → trang mở trong trình duyệt của Zalo, đóng là mất, không có biểu tượng app trên điện thoại để vào lại.

## 2. Quyết định đã chốt (11/12/2026)

| # | Quyết định |
|---|---|
| KP-D1 | Xác thực tài khoản bằng **OTP qua email** trong thời gian chưa có Zalo/SMS. SĐT phụ huynh vẫn **bắt buộc nhập** (để liên hệ), chưa xác thực. |
| KP-D2 | **Xác minh là phụ huynh bằng ngày sinh của con**, chọn trên lịch (không gõ tay). Bỏ hẳn kiểu hỏi họ tên. |
| KP-D3 | **Bỏ bước đặt mật khẩu** khi kích hoạt. Lần sau đăng nhập bằng mã gửi qua email hoặc Google. Ai muốn thì đặt mật khẩu sau trong mục Tài khoản. |
| KP-D4 | Phiếu in cho các con chỉ dùng **mã kích hoạt `/c/<mã>`**. Tạm thời không hướng dẫn quét mã trên sổ. |
| KP-D5 | Các con **chưa có tài khoản riêng**. Làm màn **"Xem cùng con"** trong tài khoản bố mẹ. Quyền tự đổi quà của tài khoản con vẫn tắt (`rewards.student_can_redeem = false`). |
| KP-D6 | Thêm màn **"Kho quà"** cho cả lớp trên màn chấm điểm của HLV và màn trình chiếu. |
| KP-D7 | **Ảnh buổi học làm sau mốc 18/12.** Nhưng **xin đồng ý ảnh buổi học ngay lúc kích hoạt** để khi có tính năng ảnh thì dùng được luôn. |
| KP-D8 | (11/12/2026) Anh Long: ở Việt Nam gần như mọi phụ huynh đều muốn có ảnh của con; lớp Vinschool Harmony cả 5 bạn đều được bố mẹ cho chụp. **Không áp quy tắc ẩn ảnh chặt của BH15** cho CLB trường học. Vẫn giữ **một ô đồng ý `class_photo` lúc kích hoạt** để có bản ghi; phụ huynh tắt được trong Tài khoản, tắt thì ảnh có con không hiện với gia đình khác. |

## 3. Phạm vi

**Có (trước 18/12):** KP1 kích hoạt rút gọn · KP2 đồng ý ảnh buổi học · KP3 màn hướng dẫn sau kích hoạt · KP4 phiếu in QR · KP5 trạng thái kết nối phụ huynh cho HLV · KP6 Xem cùng con · KP7 Kho quà của lớp.

**Không có:** ảnh buổi học (spec 03 BH15, làm tiếp sau 18/12) · thông báo đẩy Web Push · OTP qua Zalo/SMS · tài khoản đăng nhập riêng cho các con · báo cáo cuối kỳ · kênh trao đổi phụ huynh – HLV.

---

## 4. Các việc

### KP1. Kích hoạt rút gọn — từ 8 màn còn 4 màn

Áp dụng cho luồng mã kích hoạt `/c/<mã>` (luồng A). Luồng `/p/<mã sổ>` giữ nguyên.

| Màn | Nội dung |
|---|---|
| **1. Hồ sơ của con** | Tên con (che bớt như hiện tại, `masked_name`), tên trường, câu "Xem điểm và kết quả buổi golf của con". Ngay trên màn này: ô **SĐT** (bắt buộc) + ô **email** (bắt buộc) + nút **"Nhận mã qua email"**. Dưới nút: dòng nhỏ "Đã có tài khoản? Đăng nhập" và nút **"Tiếp tục với Google"**. |
| **2. Mã xác thực** | Nhập mã OTP từ email (dùng lại `OtpStep`). Nhắc "Kiểm tra cả thư mục Spam / Quảng cáo". |
| **3. Xác nhận** | Gộp 3 bước cũ vào một màn: **ngày sinh của con** (chọn trên lịch) · **họ tên bố/mẹ** · **bạn là gì của con** (Bố / Mẹ / Ông bà / Khác) · các ô đồng ý (KP2). Một nút **"Hoàn tất"**. |
| **4. Xong** | Màn hướng dẫn KP3, rồi nút **"Xem điểm của con"** → mở thẳng màn Xem cùng con (KP6). |

**Quy tắc:**

- **KP-R1.** Bỏ bước đặt mật khẩu. Tài khoản tạo xong đăng nhập lại được bằng OTP email (`signInWithOtp`, đã có ở `QuickSignIn`) hoặc Google. Nếu kỹ thuật bắt buộc phải có mật khẩu khi tạo tài khoản qua Edge Function `auth-otp`, máy chủ tự sinh mật khẩu ngẫu nhiên mạnh, **không hiện, không gửi** cho ai.
- **KP-R2.** Câu hỏi xác minh với mã kích hoạt `/c/` **luôn là ngày sinh** (`identity = 'dob'`). Bỏ nhánh hỏi họ tên trong `claim_lookup` / `claim_verify_identity`.
- **KP-R3.** Hồ sơ **chưa có ngày sinh** thì không cho kích hoạt bằng mã: màn 1 hiện "Hồ sơ của con chưa đủ thông tin. Bố mẹ vui lòng báo HLV của lớp." Không rơi về hỏi họ tên.
- **KP-R4.** Ngày sinh chọn bằng bộ chọn ngày (ngày / tháng / năm, 3 ô chọn), so sánh bằng giá trị ngày, không so chuỗi.
- **KP-R5.** Giữ nguyên quy tắc khoá khi nhập sai nhiều lần (`identity_locked`). Màn bị khoá hiện rõ: "Bạn đã nhập sai quá số lần cho phép. Vui lòng thử lại sau N phút hoặc liên hệ HLV của lớp."
- **KP-R6.** Bỏ màn "Thông tin con" (giới tính, mục tiêu golf) khỏi luồng này. Các trường đó phụ huynh bổ sung sau trong hồ sơ con.
- **KP-R7.** Nếu người đang đăng nhập đã là người giám hộ của con (`relation = 'guardian'`), quét mã thì vào thẳng màn Xem cùng con, không hỏi gì.
- **KP-R8.** Nếu đăng nhập bằng Google, sau khi đăng nhập quay lại đúng mã đang kích hoạt (`next`), và vẫn bắt nhập SĐT ở màn 3.

### KP2. Đồng ý ảnh buổi học — tách khỏi đồng ý truyền thông

Hiện chỉ có `consents.type = 'photo'`: "Cho phép dùng ảnh/video của con cho hoạt động **truyền thông** của VN Centre". Đó là việc khác với ảnh buổi học gửi riêng cho gia đình.

- Thêm loại `class_photo` vào ràng buộc `consents.type`.
- Màn 3 có hai ô, **không tích sẵn**:
  1. *"Cho phép HLV chụp ảnh con trong buổi học để gửi riêng cho gia đình trên app"* (`class_photo`) — **luôn hỏi**, không phụ thuộc `requires_photo_consent` của trường.
  2. *"Cho phép VN Centre dùng ảnh/video của con cho hoạt động truyền thông (không bắt buộc)"* (`photo`) — giữ như hiện tại.
- Ô điều khoản + quyền riêng tư giữ nguyên, bắt buộc.
- Phụ huynh đổi được hai ô ảnh trong mục Tài khoản (`set_consent` đã có, chỉ cần nhận loại mới).

### KP3. Màn hướng dẫn sau kích hoạt

Hiện ngay ở màn 4, và vào lại được từ menu Tài khoản → "Cài app lên điện thoại".

- **Nhận biết trình duyệt trong app** (user agent chứa `Zalo`, `FBAN`, `FBAV`, `Instagram`): hiện băng vàng trên cùng mọi trang: *"Bạn đang mở trong Zalo. Bấm ⋯ → Mở bằng trình duyệt để lưu đăng nhập."*
- **iPhone (Safari):** 3 hình minh hoạ — bấm nút Chia sẻ → "Thêm vào MH chính" → "Thêm".
- **Android (Chrome):** dùng sự kiện `beforeinstallprompt` để hiện nút **"Cài Golf Passport"** một chạm; không có thì hướng dẫn ⋮ → "Thêm vào màn hình chính".
- Dòng cuối: *"Lần sau mở biểu tượng Golf Passport → Đăng nhập → nhập email → nhập mã."*

### KP4. Phiếu in QR cho các con

Nút **"In phiếu kết nối phụ huynh"** ở hai chỗ: trang lớp của admin (`ClassDetailPage`, cạnh nút xuất mã đang có) và màn lớp học của HLV (menu đầu màn).

- Dữ liệu: `class_claim_codes(p_class_id)` đã có. Chỉ in các bạn **chưa kích hoạt** (`used = false`); có công tắc "In cả bạn đã kích hoạt".
- Bạn nào **thiếu ngày sinh** thì không in, báo danh sách "Cần nhập ngày sinh trước khi in: …" (vì KP-R3).
- Khổ: **A6, 4 phiếu trên một tờ A4**, có đường cắt. Mở cửa sổ in như `PartnersAdmin` đang làm (`window.print()`), QR sinh bằng thư viện `qrcode` đã có trong `package.json`.
- **Mặt trước:** logo Golf Passport · dòng lớn **"Bố mẹ quét để xem điểm và kết quả buổi golf của con"** · tên con (đầy đủ, vì phiếu trao tận tay) · lớp, trường · mã QR to (≥ 4 cm) trỏ `https://app.vncentre.net/c/<mã>` · mã chữ dạng `XXXX-XXXX` dưới QR để gõ tay.
- **Mặt sau:** nội dung ở **Phụ lục A** (in 2 mặt, hoặc in mặt sau thành tờ riêng).

### KP5. Trạng thái kết nối phụ huynh cho HLV

Trên màn lớp học (`/coach/live/:classId`):

- Đầu màn: dòng **"Phụ huynh đã kết nối: 3/5 · Đã xem tóm tắt buổi gần nhất: 2/3"**.
- Mỗi thẻ học viên có một dấu nhỏ:
  - ⚪ **Chưa kết nối** (chưa có người giám hộ có tài khoản)
  - 🟡 **Đã kết nối, chưa xem**
  - 🟢 **Đã xem** tóm tắt buổi gần nhất
  - 🔴 **Thiếu ngày sinh** (không in được phiếu, không kích hoạt được)
- Chạm dấu: hiện thời điểm kết nối và thời điểm xem. **Không hiện SĐT, email của phụ huynh** cho HLV.
- Sau khi bấm "Gửi tóm tắt cho phụ huynh", nút đổi thành "Đã gửi · 2/3 đã xem".

**Dữ liệu:**

- Thêm vào `notifications` hai cột có thể trống: `student_id uuid` và `ref_id uuid`. `class_live_send_summary` ghi `student_id` và `ref_id = class_sessions.id`. Sửa `notify_student_guardians` nhận thêm hai tham số tuỳ chọn; mọi chỗ gọi cũ chạy như cũ.
- **"Đã xem"** = có ít nhất một thông báo `class_summary` của bạn đó cho buổi đó có `read_at` không trống. Mở màn Xem cùng con (KP6) cũng **tự đánh dấu đã đọc** các thông báo `class_summary` của con.
- RPC mới `class_live_parent_status(p_class_id)` → mỗi bạn: `student_id`, `has_dob`, `connected_at`, `last_session_id`, `summary_sent`, `seen_at`. Quyền: như quyền xem màn lớp học (admin, HLV trưởng, HLV lớp).

### KP6. Màn "Xem cùng con" cho phụ huynh

Đường dẫn `/app/children/:studentId/kid`. Nút lớn **"Xem cùng con"** đầu trang hồ sơ con. Sau khi kích hoạt (KP1 màn 4) và khi bấm vào thông báo `class_summary` đều mở thẳng màn này.

Thiết kế cho các con 6–10 tuổi cầm máy: chữ to, ít chữ, nhiều hình. Màu theo Golf Passport như app hiện tại.

Từ trên xuống:

1. Ảnh và tên con.
2. **Điểm hôm nay** (buổi gần nhất) — số rất to, kèm ngày và chủ đề buổi.
3. **Tổng điểm tích luỹ** và **điểm đổi quà hiện có** (hai số, có chú thích ngắn: "Tổng con đã được" / "Con đang có để đổi quà").
4. **Thanh tiến độ** đến món quà rẻ nhất mà con **chưa đủ điểm**: ảnh món quà + "Còn 30 điểm nữa".
5. **Quà con đổi được ngay** — lưới ảnh có dấu ✓, số lượng còn. Nút **"Đổi quà"** mở cửa hàng đã có (`/app/children/:id/gifts`, `gift_order_place`) — chỉ bố mẹ bấm được.
6. **Lời khen của HLV buổi gần nhất** (điểm nổi bật + nhận xét từ `class_live_student_report`).
7. Mục **"Ảnh buổi học"** để chỗ sẵn, hiện "Sắp có" (KP-D7).

Dùng lại: `class_live_student_report`, `gift_catalog`, ví điểm (`reward_available`). Không tạo bảng mới.

**Bảo vệ trẻ em (phụ lục F mục F6):** không hiện thứ hạng, không so sánh với bạn khác, không hiện tiền, không lời nhắc ép buộc.

### KP7. Màn "Kho quà" của lớp

Đường dẫn `/coach/live/:classId/gifts` — không logo, toàn màn hình như màn trình chiếu (`ShowPage`). Nút "Kho quà" ở đầu màn chấm điểm và một tab thứ ba trên màn trình chiếu (cạnh Cá nhân / Hai đội).

- Lưới thẻ quà: **ảnh lớn**, tên, **số điểm**, **còn N món** (hết thì mờ, ghi "Hết quà").
- Gồm quà chung + quà riêng của lớp (`gift_visible_to`), sắp theo điểm tăng dần.
- Chạm một món: hiện **tên các bạn trong lớp đã đủ điểm đổi món này** (chỉ tên, không hiện số điểm từng bạn, không xếp hạng).
- Từ đây HLV chạm tên một bạn → mở tab "Đổi quà" của bạn đó (đã có trong `GiftsPanel`).
- RPC mới `class_live_gift_board(p_class_id)`: danh sách quà + với mỗi món, danh sách `student_id` đủ điểm. Quyền như màn lớp học.

**Kiểm tra trước:** anh Long báo (11/12/2026) **chưa thấy tab "Đổi quà"** khi dùng màn chấm điểm. Trong code, tab này nằm trong thẻ từng bạn (chạm tên → Nhận xét / **Đổi quà** / Hồ sơ / Lịch sử, `GiftsPanel.tsx`, spec 31 việc 6, migration `20261128000004_class_live_more.sql`). Việc đầu tiên: kiểm tra bản đang chạy ở app.vncentre.net đã có migration và bản build từ 28/11 chưa; nếu chưa thì triển khai trước. Ngoài ra đưa nút **"Kho quà"** ra hẳn đầu màn chấm điểm để không phải tìm.

**Lưu ý:** màn này **trống nếu chưa nhập quà**. Anh Long nhập danh mục quà (ảnh, điểm, số lượng) trong admin hoặc "Thêm quà của lớp" trước 16/12.

---

## 4b. Bổ sung 11/12/2026 — Hồ sơ học tập đầy đủ từ buổi đầu khoá

Anh Long yêu cầu (11/12/2026): khoá học ở Vinschool Harmony **còn khoảng 3 tuần là kết thúc**. Buổi nào anh cũng đã chụp ảnh các con. **Từ buổi 18/12**, bố mẹ đăng nhập phải xem được **toàn bộ quá trình học của con từ buổi đầu**: mỗi buổi học gì, ảnh, điểm, nhận xét; cùng hồ sơ Golf Passport và lộ trình học bổng đã có.

Hiện trạng: `class_sessions` chỉ có dữ liệu từ 27/11/2026 (ngày bắt đầu dùng màn lớp học). Các buổi từ 18/09 đến 20/11 chưa có trong app. Ảnh buổi học chưa có kho lưu (BH15 chưa build).

### KP8. Ảnh buổi học — tải hàng loạt, tự xếp vào buổi theo ngày chụp

- Kho **riêng tư** `session-media`, xem qua link có hạn. Bảng mới `class_session_media`: `id`, `class_id`, `session_id` (trống được), `storage_path`, `taken_at`, `width`, `height`, `uploaded_by`, `status` (`active` / `hidden`), `created_at`.
- Màn **"Tải ảnh lên"** trên màn lớp học (HLV) và trang lớp (admin): chọn nhiều ảnh một lần (cả trăm ảnh).
- Máy người dùng đọc **ngày chụp gốc** trong ảnh (EXIF `DateTimeOriginal`, thư viện `exifr`), nén còn ≤ 1600px cạnh dài bằng `lib/compressImage.ts` đã có, rồi mới tải lên.
- **Tự xếp buổi:** ảnh chụp đúng ngày có buổi của lớp → vào buổi đó. Ngày chưa có buổi → **tự tạo buổi** ngày đó (KP9). Ảnh không đọc được ngày chụp → vào mục **"Chưa xếp buổi"**, HLV kéo thả hoặc chọn buổi.
- **Tải theo buổi đã chọn (11/12/2026, anh Long):** anh Long tự xếp ảnh mỗi buổi vào một thư mục riêng. Màn tải ảnh vì vậy có thêm cách **chọn buổi trước rồi tải cả thư mục vào buổi đó**, không cần đọc ngày chụp. Đọc ngày chụp chỉ dùng khi tải lẫn nhiều buổi một lúc.
- HLV ẩn được từng ảnh (ảnh mờ, nhắm mắt…) trước khi phụ huynh thấy.
- **Ai thấy ảnh (KP-D8):** bản đầu, **mọi gia đình trong lớp thấy toàn bộ ảnh của buổi** con mình học, không cần gắn tên từng bạn. Gia đình nào tắt đồng ý `class_photo` thì HLV được nhắc ẩn các ảnh có bạn đó. Gắn tên từng bạn và lọc "ảnh có con" làm bản sau.
- Lưu ý cho người tải: **tải ảnh gốc từ iPhone** (AirDrop sang máy tính, hoặc chọn trực tiếp từ thư viện ảnh trên điện thoại). Ảnh đã gửi qua Zalo hoặc Messenger **mất ngày chụp**.

### KP9. Nhập lại các buổi học cũ

- Admin / HLV lớp có nút **"Thêm buổi cũ"**: ngày, số buổi, chủ đề (chọn từ giáo án `class_live.topics`). Buổi cũ không có điểm danh, không cộng điểm.
- Buổi tự tạo từ ảnh (KP8) đánh số theo thứ tự ngày, chủ đề tự gợi ý theo số buổi; HLV sửa lại được.
- Có thể thêm **nhận xét lớp** cho từng buổi cũ (1–2 dòng) để phụ huynh đọc.
- Không đụng tới điểm trong ví: điểm khởi đầu đã nhập (spec 31) giữ nguyên.

### KP10. "Hành trình học của con" trong hồ sơ phụ huynh

Thêm vào màn Xem cùng con (KP6) và hồ sơ con một mục **"Hành trình học"**: dòng thời gian từ buổi đầu đến buổi gần nhất, mới nhất ở trên.

- Mỗi buổi: ngày, **Buổi N · chủ đề**, nhận xét lớp, điểm hôm nay của con (nếu có), nhận xét riêng của HLV cho con (nếu có), **dải ảnh** chạm để xem to và lưu về máy.
- Đầu mục: tổng số buổi đã học / tổng số buổi của khoá, tổng điểm.
- Ngay dưới là các phần **đã có sẵn** trong hồ sơ con, chỉ cần đưa lên dễ thấy: sổ Golf Passport (level, giai đoạn), chứng nhận, **lộ trình học bổng** (`ScholarshipChecklist`).
- Mở thông báo `class_summary` thì cuộn thẳng tới buổi đó.

### KP11. Báo cáo buổi học cho nhà trường — nhập một lần, ra hai bản (bổ sung 11/12/2026)

Nhà trường yêu cầu **báo cáo từng buổi kèm ảnh** gửi cô phụ trách để chuyển về các gia đình. Thực tế ở Vinschool Harmony, nội dung nhiều buổi **đã điều chỉnh khác giáo án** vì lớp khó quản lý; báo cáo phải ghi đúng thực tế.

- Mỗi buổi (`class_sessions`) thêm ba trường: `planned_topic` (chủ đề theo giáo án, tự điền theo số buổi), `actual_content` (thực tế đã dạy, 1–3 dòng), `adjust_note` (điều chỉnh vì sao, không bắt buộc). Chủ đề hiện có (`topic`) giữ nguyên làm tên buổi.
- HLV nhập ngay trên màn lớp học, ô "Thực tế đã dạy" có sẵn nút nói thành chữ như ô ghi chú.
- Nút **"Báo cáo cho nhà trường"** trên trang lớp: chọn một buổi hoặc một khoảng ngày → trang in / PDF gồm: thông tin lớp, từng buổi (ngày, giáo án, thực tế, điều chỉnh, chuyên cần x/y, nhận xét lớp, 4–6 ảnh đẹp nhất), không có điểm từng con và không có nhận xét riêng từng con.
- Cùng dữ liệu đó hiện trong **Hành trình học của con** (KP10) cho phụ huynh, kèm phần riêng của con (điểm, nhận xét cá nhân).
- Dữ liệu cũ từ 18/09: nhập qua KP9 (buổi cũ), có thể chỉ ghi `actual_content` ngắn.

### Ưu tiên khi không kịp

Cho 18/12 cần chắc chắn có: **KP1, KP4, KP6, KP8, KP9, KP10**. Được phép lùi sang buổi 25/12: **KP5, KP7, KP3** (hướng dẫn cài app có thể in trên giấy thay thế).

Việc của anh Long cho phần này: chép **toàn bộ ảnh gốc các buổi** của lớp vào một album trên iPhone; ghi **danh sách ngày các buổi đã dạy** (và chủ đề nếu nhớ) để đối chiếu với buổi tự tạo từ ảnh.

---

## 5. Kịch bản kiểm tra (chạy trên điện thoại thật trước 18/12)

| # | Kịch bản | Kết quả đúng |
|---|---|---|
| 1 | Phụ huynh mới quét phiếu bằng camera iPhone | 4 màn, dưới 2 phút, kết thúc ở Xem cùng con |
| 2 | Như trên, quét bằng Zalo | Có băng vàng hướng dẫn mở bằng trình duyệt; vẫn kích hoạt được |
| 3 | Chọn sai ngày sinh | Báo sai, còn lại N lần; quá số lần thì khoá và hiện "liên hệ HLV" |
| 4 | Hồ sơ thiếu ngày sinh | Không kích hoạt được, báo liên hệ HLV; HLV thấy dấu 🔴; nút in bỏ qua bạn này |
| 5 | Kích hoạt bằng Google | Quay lại đúng mã, vẫn phải nhập SĐT, kết thúc ở Xem cùng con |
| 6 | Phụ huynh đã kích hoạt quét lại phiếu | Vào thẳng Xem cùng con |
| 7 | Mã đã dùng, người khác quét | Báo "Mã đã được dùng", không lộ thông tin con |
| 8 | Đăng xuất rồi đăng nhập lại bằng email + mã | Vào được, thấy con |
| 9 | HLV gửi tóm tắt, phụ huynh mở thông báo | Mở Xem cùng con; HLV thấy 🟢 và "1/… đã xem" |
| 10 | Kho quà trên màn trình chiếu | Thấy đủ quà, số lượng còn; chạm món thấy tên các bạn đủ điểm, không thấy điểm từng bạn |
| 11 | Đổi quà từ Xem cùng con | Trừ điểm đổi quà, tổng tích luỹ giữ nguyên, số lượng quà giảm 1 |
| 12 | In phiếu lớp 5 bạn | 2 tờ A4, QR quét được ra đúng `/c/<mã>` của từng bạn |
| 14 | Tải 50 ảnh gốc của 3 buổi khác ngày | Ảnh tự vào đúng 3 buổi; buổi chưa có được tự tạo; ảnh gửi qua Zalo rơi vào "Chưa xếp buổi" |
| 15 | Phụ huynh mở Hành trình học | Thấy đủ các buổi từ buổi đầu, ảnh từng buổi, nhận xét; lưu được ảnh về máy |
| 13 | Ô đồng ý ảnh | Không tích sẵn; lưu đúng `class_photo` và `photo`; đổi lại được trong Tài khoản |

Mỗi việc kèm migration riêng và kiểm thử SQL trong `supabase/tests/`, cùng cách làm với spec 31.

## 6. Thứ tự làm và lịch

| Ngày | Việc | Ai |
|---|---|---|
| T2 14/12 | KP1 + KP2 (kích hoạt rút gọn, đồng ý ảnh) | Code |
| T2 14/12 | Nhập **ngày sinh 5 bạn** Vinschool Harmony; nhập **danh mục quà** | Anh Long |
| T3 15/12 | KP4 (in phiếu) + KP3 (hướng dẫn cài app) | Code |
| T3 15/12 | Gửi nhà trường tin Zalo mẫu (Phụ lục B) để duyệt | Anh Long |
| T4 16/12 | KP5 + KP6 + KP7 | Code |
| T5 17/12 | Chạy 13 kịch bản trên iPhone và Android thật; **in phiếu** | Anh Long |
| T6 18/12 | Phát phiếu cuối buổi, hỗ trợ tại cổng đón (Phụ lục C); nhà trường gửi tin Zalo | Anh Long + HLV |

Nếu chậm: **KP1, KP4, KP6 là bắt buộc** cho 18/12. KP5, KP7 lùi được sang buổi sau.

---

## Phụ lục A · Mặt sau phiếu — hướng dẫn 3 bước

> **Kết nối Golf Passport của con — 2 phút**
>
> **① Mở CAMERA điện thoại** (không dùng Zalo) và hướng vào mã QR mặt trước. Bấm vào đường dẫn hiện lên.
>
> **② Nhập số điện thoại và email** của bố/mẹ → bấm "Nhận mã qua email" → mở email, nhập mã 6 số. *(Không thấy email? Xem thư mục Spam/Quảng cáo.)*
>
> **③ Chọn ngày sinh của con**, chọn bố/mẹ, tích đồng ý → **Hoàn tất**.
>
> ✅ Xong! Bố mẹ và con cùng xem **điểm hôm nay, tổng điểm, quà con đổi được** và nhận xét của HLV sau mỗi buổi.
>
> 📱 Lần sau: mở **app.vncentre.net** → Đăng nhập → nhập email → nhập mã.
>
> Cần hỗ trợ: nhắn HLV của lớp hoặc hotline VN Centre *(anh Long điền số)*.

## Phụ lục B · Tin Zalo mẫu để nhà trường gửi nhóm lớp

> Kính gửi Quý phụ huynh CLB Golf,
>
> Từ buổi học hôm nay, sau mỗi buổi, Quý phụ huynh có thể xem **điểm, nhận xét của HLV và quà các con đổi được** trên ứng dụng Golf Passport của VN Centre.
>
> Mỗi bạn nhỏ được phát **một phiếu có mã QR** mang về nhà. Quý phụ huynh vui lòng dùng **camera điện thoại** quét mã và làm theo 3 bước ở mặt sau phiếu (khoảng 2 phút). Khi kích hoạt, ứng dụng sẽ hỏi **ngày sinh của con** để xác nhận đúng phụ huynh.
>
> HLV sẽ có mặt tại cổng đón sau buổi học để hỗ trợ trực tiếp.
>
> Trân trọng cảm ơn Quý phụ huynh!

*(Tin này không chứa đường dẫn riêng của bạn nào, nên gửi vào nhóm chung được.)*

## Phụ lục C · Quy trình tại lớp cho HLV

**Trước buổi**
1. Mở màn lớp học: kiểm tra không còn bạn nào có dấu 🔴 thiếu ngày sinh.
2. In phiếu (KP4), cắt, kiểm tra đúng tên từng bạn.

**Cuối buổi (5 phút)**
3. Chấm điểm, điểm danh như thường lệ → bấm **"Gửi tóm tắt cho phụ huynh"**.
4. Mở **Kho quà** trên màn trình chiếu cho cả lớp xem; nói với các con: *"Về đưa phiếu cho bố mẹ quét để xem điểm và chọn quà nhé."*
5. Phát phiếu **tận tay từng bạn**, dặn cất vào cặp.

**Tại cổng đón (10 phút)** — cách có tỉ lệ kích hoạt cao nhất
6. Gặp phụ huynh đến đón, mời quét ngay. Hỗ trợ: mở camera chứ không mở Zalo, tìm email mã trong Spam, cài app ra màn hình chính.
7. Không cầm điện thoại của phụ huynh để nhập hộ; chỉ hướng dẫn.

**Sau buổi**
8. Xem dòng "Đã kết nối x/5". Buổi sau nhắc riêng các bạn ⚪ chưa kết nối (in lại phiếu nếu mất).
9. Phiếu bị mất hoặc nghi lộ mã: admin bấm "Tạo lại mã" (mã cũ hết hiệu lực) rồi in lại.

**Mục tiêu:** 5/5 phụ huynh kết nối trong 2 buổi; ≥ 4/5 xem tóm tắt mỗi buổi.

## Phụ lục D · Việc còn mở

| # | Việc | Ai quyết |
|---|---|---|
| KP-O1 | Bật OTP qua Zalo khi mẫu tin ZNS được duyệt (`auth.otp_vn_channel = 'zalo'`), khi đó SĐT được xác thực và `is_trusted_for_student` hoạt động như thiết kế | Anh Long gửi duyệt (D26) |
| KP-O2 | Ảnh buổi học (spec 03 BH15) dựa trên đồng ý `class_photo` — làm ngay sau 18/12 | Anh Long |
| KP-O3 | Gán sổ Passport giấy vào hồ sơ HLV đã tạo, để mã trên sổ không sinh hồ sơ trùng; sau đó mới hướng dẫn quét mã trên sổ | Kỹ thuật + admin |
| KP-O4 | Gửi thêm bản tóm tắt buổi qua **email** (Brevo) cho phụ huynh, vì chưa có thông báo đẩy — cần xem hạn mức email/ngày | Anh Long **(ĐX)** |
