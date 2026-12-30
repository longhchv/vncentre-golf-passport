export interface GameSummary {
  nick: string | null
  level: number | null
  title: string | null
  stars: number | null
  last_day: string | null
  days7: number
  shots7: number
  hits7: number
  answers7: number
  correct7: number
}

/** Mã nối máy: 8 ký tự trong bảng 2–9, A–Z bỏ I, L, O. Bỏ dấu gạch và khoảng trắng người dùng gõ. */
export const gameCode = (v: string) => v.toUpperCase().replace(/[^0-9A-Z]/g, '').slice(0, 8)

/** Hiện dạng ABCD-2345 khi gõ. */
export function formatGameCode(v: string) {
  const c = gameCode(v)
  return c.length > 4 ? `${c.slice(0, 4)}-${c.slice(4)}` : c
}
