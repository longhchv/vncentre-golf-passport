/** Định dạng dùng chung cho mục Tập luyện (sửa sau buổi kiểm tra trải nghiệm HLV nước ngoài, anh Long chốt 29/11/2026). */

const MONTHS_EN = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']

/** Ngày ngắn từ chuỗi 'YYYY-MM-DD': tiếng Anh "3 Dec" (tránh nhầm 03/12 với tháng 3), tiếng Việt "3/12". */
export function shortDate(iso: string, lang: string): string {
  const d = Number(iso.slice(8, 10))
  const m = Number(iso.slice(5, 7))
  if (!d || !m) return iso
  return lang === 'en' ? `${d} ${MONTHS_EN[m - 1]}` : `${d}/${m}`
}

/** Số nhiều tiếng Anh cho đơn vị đếm: 1 session, 2 sessions, 3 classes. Tiếng Việt giữ nguyên. */
export function pluralUnit(unit: string, n: number, lang: string): string {
  const u = unit.trim()
  if (lang !== 'en' || !u || n === 1) return u
  // Đơn vị nhiều chữ ("practice round"): đổi chữ cuối
  const i = u.lastIndexOf(' ')
  const head = i >= 0 ? u.slice(0, i + 1) : ''
  const w = i >= 0 ? u.slice(i + 1) : u
  if (!/^[A-Za-z]+$/.test(w)) return u
  if (/[^s]s$/i.test(w)) return u // đã ở số nhiều: "balls"
  if (/(ss|x|z|ch|sh)$/i.test(w)) return `${head}${w}es`
  if (/[^aeiou]y$/i.test(w)) return `${head}${w.slice(0, -1)}ies`
  return `${head}${w}s`
}
