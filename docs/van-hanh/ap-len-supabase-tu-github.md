# Áp lên Supabase từ GitHub (không cần máy tính)

Quy trình `.github/workflows/supabase-deploy.yml` thay cho các lệnh PowerShell `supabase db push`, `supabase functions deploy …`, `node scripts/auth-email-templates.mjs`. Chạy trên máy chủ GitHub, bấm được từ điện thoại.

## Cài một lần

1. Tạo khoá Supabase: https://supabase.com/dashboard/account/tokens → **Generate new token** → chép khoá (chỉ hiện một lần).
2. GitHub → repo `vncentre-golf-passport` → **Settings → Secrets and variables → Actions → New repository secret**:
   - `SUPABASE_ACCESS_TOKEN` = khoá vừa tạo
   - `SUPABASE_DB_PASSWORD` = mật khẩu CSDL (quên thì đặt lại ở Supabase → Project Settings → Database → Reset database password)

## Mỗi lần áp

GitHub (app hoặc trình duyệt) → tab **Actions** → **Áp lên Supabase** → **Run workflow**.

| Ô | Mặc định | Ý nghĩa |
|---|---|---|
| Áp migration mới | bật | `supabase db push` (chỉ áp migration chưa có trên Supabase) |
| Dừng nếu số migration sắp áp nhiều hơn | 5 | Chống áp nhầm lại từ đầu nếu lịch sử migration trên Supabase bị lệch. Xem bước "Xem trước migration" để biết sẽ áp gì |
| Edge Function cần triển khai | login-link league-bridge auth-otp cls-bridge admin-users | Tên thư mục trong `supabase/functions`, cách nhau bằng dấu cách. Để trống = không triển khai |
| Cập nhật mẫu email | bật | Mẫu email đăng nhập (mã 6 số), mời, đặt lại mật khẩu |

Chạy xong: dấu xanh là đạt; dấu đỏ thì bấm vào bước bị đỏ để xem lỗi (khoá chưa đặt, mật khẩu sai, migration lỗi…). Không có bước nào in khoá ra màn hình.
