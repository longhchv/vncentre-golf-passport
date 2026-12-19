// Spec 37 · KP1: phần tính toán thuần của luồng kích hoạt bằng mã trên phiếu (có kiểm thử riêng).

/** Ngày / tháng / năm chọn ở 3 ô → 'YYYY-MM-DD'; ngày không có thật (31/02…) → null. */
export function dobToIso(day: string, month: string, year: string): string | null {
  const d = Number(day)
  const m = Number(month)
  const y = Number(year)
  if (!Number.isInteger(d) || !Number.isInteger(m) || !Number.isInteger(y) || !d || !m || !y) return null
  const dt = new Date(Date.UTC(y, m - 1, d))
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== m - 1 || dt.getUTCDate() !== d) return null
  return `${y}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`
}

/** Năm sinh cho học viên 2–20 tuổi, mới nhất ở trên. */
export function yearOptions(today: Date): number[] {
  const y = today.getFullYear()
  return Array.from({ length: 19 }, (_, i) => y - 2 - i)
}

/** Trình duyệt trong app (Zalo, Facebook, Instagram): đóng là mất đăng nhập → nhắc mở bằng trình duyệt. */
export function isInAppBrowser(ua: string): boolean {
  return /Zalo|FBAN|FBAV|FB_IAB|Instagram|Messenger/i.test(ua)
}
