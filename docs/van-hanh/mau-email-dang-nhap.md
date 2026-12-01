# Mẫu email đăng nhập — dán vào Supabase Dashboard

Không cần lệnh hay khoá. Mở https://supabase.com/dashboard/project/zrfipnqkjrhzrscaaeth/auth/templates
(Authentication → Emails → Templates). Với từng mẫu dưới đây: chọn đúng tab, dán **Subject** vào ô Subject, dán khối **Body**
vào ô Message body (chế độ Source / HTML), bấm **Save**.

Sau đó: Authentication → Sign In / Providers → **Email**: Email OTP Length = **6**, Email OTP Expiration = **600** giây (10 phút) → Save.

Thời hạn này áp dụng cả cho link mời và link đặt lại mật khẩu: link chỉ dùng được **một lần, trong 10 phút**.

**Link mời / đặt lại mật khẩu (01/12/2026):** hai mẫu cuối không dùng `{{ .ConfirmationURL }}` nữa mà trỏ về
`app.vncentre.net/reset-password?token_hash=…`. Trang đó chỉ xác minh khi người dùng bấm **Tiếp tục**, nên Zalo, Messenger
hay máy quét email mở trước link để làm ô xem trước cũng không làm link hết hạn. Nếu đã dán mẫu cũ, dán lại hai mẫu này.

## Magic link (đăng nhập bằng mã)

**Subject**

```
{{ .Token }} là mã đăng nhập VN Centre Golf Passport
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Mã đăng nhập VN Centre Golf Passport của bạn là:</p>
  <p style="font-size:32px;font-weight:bold;letter-spacing:8px;margin:16px 0">{{ .Token }}</p>
  <p style="color:#555;font-size:14px">Mã có hiệu lực trong 10 phút. Không chia sẻ mã này với bất kỳ ai, kể cả người tự nhận là nhân viên VN Centre.
  Nếu bạn không yêu cầu mã này, hãy bỏ qua email.</p>
  <p style="color:#555;font-size:14px">Đăng nhập bằng email này, không cần nhớ mã VNC.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>Your sign-in code is <b>{{ .Token }}</b>. It is valid for 10 minutes. Do not share it with anyone. If you did not request it, ignore this email. Sign in with this email; no need to remember a VNC code.</p>
</div>
```

## Confirm signup (xác nhận đăng ký)

**Subject**

```
{{ .Token }} là mã xác nhận đăng ký VN Centre Golf Passport
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Cảm ơn bạn đã đăng ký VN Centre Golf Passport. Mã xác nhận của bạn là:</p>
  <p style="font-size:32px;font-weight:bold;letter-spacing:8px;margin:16px 0">{{ .Token }}</p>
  <p style="color:#555;font-size:14px">Mã có hiệu lực trong 10 phút. Không chia sẻ mã này với bất kỳ ai, kể cả người tự nhận là nhân viên VN Centre.
  Nếu bạn không yêu cầu mã này, hãy bỏ qua email.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>Thanks for signing up. Your confirmation code is <b>{{ .Token }}</b>. It is valid for 10 minutes. Do not share it with anyone. If you did not request it, ignore this email.</p>
</div>
```

## Change email address (đổi email)

**Subject**

```
{{ .Token }} là mã xác nhận đổi email VN Centre Golf Passport
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Bạn đang đổi email đăng nhập VN Centre Golf Passport. Mã xác nhận của bạn là:</p>
  <p style="font-size:32px;font-weight:bold;letter-spacing:8px;margin:16px 0">{{ .Token }}</p>
  <p style="color:#555;font-size:14px">Mã có hiệu lực trong 10 phút. Không chia sẻ mã này với bất kỳ ai, kể cả người tự nhận là nhân viên VN Centre.
  Nếu bạn không yêu cầu mã này, hãy bỏ qua email.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>You are changing your sign-in email. Your confirmation code is <b>{{ .Token }}</b>. It is valid for 10 minutes. Do not share it with anyone. If you did not request it, ignore this email.</p>
</div>
```

## Reauthentication (xác thực lại)

**Subject**

```
{{ .Token }} là mã xác thực VN Centre Golf Passport
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Mã xác thực của bạn là:</p>
  <p style="font-size:32px;font-weight:bold;letter-spacing:8px;margin:16px 0">{{ .Token }}</p>
  <p style="color:#555;font-size:14px">Mã có hiệu lực trong 10 phút. Không chia sẻ mã này với bất kỳ ai, kể cả người tự nhận là nhân viên VN Centre.
  Nếu bạn không yêu cầu mã này, hãy bỏ qua email.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>Your verification code is <b>{{ .Token }}</b>. It is valid for 10 minutes. Do not share it with anyone. If you did not request it, ignore this email.</p>
</div>
```

## Invite user (mời nhân viên)

**Subject**

```
Lời mời tham gia VN Centre Golf Passport / Invitation
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Bạn được mời sử dụng <b>VN Centre Golf Passport</b> với vai trò nhân viên. Bấm nút dưới đây để đặt mật khẩu và đăng nhập.</p>
  <p style="margin:24px 0"><a href="https://app.vncentre.net/reset-password?token_hash={{ .TokenHash }}&amp;type=invite" style="display:inline-block;background:#B06829;color:#ffffff;text-decoration:none;padding:12px 24px;border-radius:10px;font-weight:bold">Đặt mật khẩu / Set password</a></p>
  <p style="color:#555;font-size:14px">Link chỉ dùng được một lần, trong 10 phút. Nếu bạn không chờ lời mời này, hãy bỏ qua email.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>You have been invited to use <b>VN Centre Golf Passport</b> as a staff member. Use the button above to set your password and sign in. The link can be used once, within 10 minutes; if you were not expecting it, please ignore this email.</p>
</div>
```

## Reset password (đặt lại mật khẩu)

**Subject**

```
Đặt lại mật khẩu VN Centre Golf Passport / Reset your password
```

**Body**

```html
<div style="font-family:Arial,sans-serif;color:#080634;max-width:520px;margin:0 auto;padding:24px">
  <img src="https://app.vncentre.net/logo.png" width="96" height="96" alt="VN Centre Golf Passport" style="display:block;border-radius:16px;margin:0 0 16px">
  <h2 style="margin:0 0 16px">VN Centre Golf Passport</h2>
  <p>Xin chào,</p>
  <p>Chúng tôi nhận được yêu cầu đặt lại mật khẩu cho tài khoản của bạn. Bấm nút dưới đây để đặt mật khẩu mới.</p>
  <p style="margin:24px 0"><a href="https://app.vncentre.net/reset-password?token_hash={{ .TokenHash }}&amp;type=recovery" style="display:inline-block;background:#B06829;color:#ffffff;text-decoration:none;padding:12px 24px;border-radius:10px;font-weight:bold">Đặt lại mật khẩu / Reset password</a></p>
  <p style="color:#555;font-size:14px">Nếu bạn không yêu cầu, hãy bỏ qua email này; mật khẩu hiện tại vẫn giữ nguyên.</p>
  <hr style="border:none;border-top:1px solid #ddd;margin:24px 0">
  <p>Hello,</p>
  <p>We received a request to reset your password. Use the button above to choose a new one. If you did not request this, you can ignore this email.</p>
</div>
```
