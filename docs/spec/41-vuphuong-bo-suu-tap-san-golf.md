# 41 · vuphuong.vncentre.net — My Golf Course Collection

Ngày: 31/12/2026. Người yêu cầu: Vũ Anh Long · Người soạn: Minh (Claude).

Mỗi sân golf ông Vũ Phương đã chơi (theo số thứ tự) là một cột mốc. Khoảnh khắc, sự kiện, di sản, chuyến đi gắn quanh số sân.

| Chỗ | Nội dung |
|---|---|
| Migration `20261231000045_vuphuong_site.sql` | Bảng `vuphuong_items`, `vuphuong_editors`; hàm `vuphuong_*`; kho ảnh công khai `vuphuong`; thêm `vuphuong` vào `sso.apps`; nạp 49 sân và 26 khoảnh khắc khi bảng còn trống. |
| Edge Function `login-link` | `SESSION_APPS` thêm `vuphuong`. |
| Trang tĩnh | `/` đọc `vuphuong_public()`; `/quan-tri/` đăng nhập qua `/sso?app=vuphuong`. |

Quyền sửa: admin Golf Passport, hoặc người được admin thêm trong mục "Người được sửa" (mã VNC, email, SĐT). Xoá là ẩn (`deleted_at`), gọi `vuphuong_delete(id, true)` để khôi phục.

Triển khai: Actions → Áp lên Supabase, migrations = true, functions = `login-link`, email_templates = false.
