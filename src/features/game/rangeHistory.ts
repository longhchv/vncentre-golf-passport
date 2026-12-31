/** Một nhóm cú đánh trong ngày: cùng thiết bị đo, loại bóng, gậy và mục tiêu. Khoảng cách là yard, tg = 0 là không đặt mục tiêu. */
export interface RangeRow {
  d: string
  src: string
  b: string
  c: string
  tg: number
  n: number
  h: number
  ca: number | null
  t0: number | null
  t1: number | null
  dv: string | null
}

export const CLUBS: Record<string, string> = {
  dr: 'Driver', w3: 'Gỗ 3', w5: 'Gỗ 5', h4: 'Hybrid 4', h5: 'Hybrid 5', i4: 'Sắt 4', i5: 'Sắt 5', i6: 'Sắt 6', i7: 'Sắt 7', i8: 'Sắt 8', i9: 'Sắt 9',
  pw: 'Pitching wedge', gw: 'Gap wedge', sw: 'Sand wedge', lw: 'Lob wedge',
}
const ORDER = Object.keys(CLUBS)

/** Tên gậy theo ngôn ngữ đang xem. */
export const clubName = (c: string, en: boolean) => {
  const n = CLUBS[c] ?? c
  return en ? n.replace(/^Gỗ (\d)$/, '$1 wood').replace(/^Sắt (\d)$/, '$1 iron').replace(/^Hybrid (\d)$/, '$1 hybrid') : n
}

export interface RangeDay {
  day: string
  shots: number
  aimed: number
  hits: number
  sources: string[]
  devices: string[]
  from: number | null
  to: number | null
  rows: RangeRow[]
}

/** Gom các dòng thành từng ngày, mới nhất ở trên. Tỉ lệ vào chỉ tính các cú có mục tiêu. */
export function rangeDays(rows: RangeRow[]): RangeDay[] {
  const by = new Map<string, RangeRow[]>()
  for (const r of rows) by.set(r.d, [...(by.get(r.d) ?? []), r])
  return [...by.entries()].sort((a, b) => (a[0] < b[0] ? 1 : -1)).map(([day, L]) => {
    const aimed = L.filter((r) => r.tg > 0), sum = (a: RangeRow[], k: 'n' | 'h') => a.reduce((s, r) => s + r[k], 0)
    const t0 = L.map((r) => r.t0).filter((v): v is number => v != null), t1 = L.map((r) => r.t1).filter((v): v is number => v != null)
    return {
      day, shots: sum(L, 'n'), aimed: sum(aimed, 'n'), hits: sum(aimed, 'h'),
      sources: [...new Set(L.map((r) => r.src))], devices: [...new Set(L.flatMap((r) => (r.dv ? r.dv.split(', ') : [])))],
      from: t0.length ? Math.min(...t0) : null, to: t1.length ? Math.max(...t1) : null,
      rows: [...L].sort((a, b) => ORDER.indexOf(a.c) - ORDER.indexOf(b.c) || a.tg - b.tg),
    }
  })
}

export const pct = (h: number, n: number) => (n > 0 ? Math.round((h / n) * 100) : 0)
