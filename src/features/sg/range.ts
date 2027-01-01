import type { RangeRow } from '@/features/game/rangeHistory'
import type { Band, Focus, Hole } from './engine'
import { clubStats } from './gps'

/**
 * Nối với Driving Range của VN Centre Golf Simulator (spec 40): buổi tập đã lên mã VNC ở game_range.
 * Từ sân tập: carry từng gậy đặt cạnh cự ly đo trên sân. Từ sân thật: nhóm cú mất nhiều gậy thành bài tập có gậy, mục tiêu, số quả.
 */
const CODE: Record<string, string> = {
  Driver: 'dr', '3W': 'w3', '5W': 'w5', '4H': 'h4', '5H': 'h5', '4i': 'i4', '5i': 'i5', '6i': 'i6', '7i': 'i7', '8i': 'i8', '9i': 'i9', PW: 'pw', GW: 'gw', SW: 'sw', LW: 'lw',
}
/** Chỉ tính cú do máy đo thật, đánh bóng golf. HLV chấm tay thì không có cự ly thật. */
const real = (r: RangeRow) => r.src !== 'coach' && r.src !== 'try' && r.b === 'golf'
const dayBefore = (day: string, n: number) => new Date(Date.parse(`${day}T00:00:00Z`) - n * 86400000).toISOString().slice(0, 10)

export interface ClubLine { club: string; range: number | null; rangeN: number; course: number | null; courseN: number; max: number | null }

/** Carry trung bình từng gậy trong 90 ngày, theo mã gậy của Simulator. */
function carries(rows: RangeRow[], today: string) {
  const from = dayBefore(today, 90)
  const m = new Map<string, { n: number; s: number }>()
  for (const r of rows) {
    if (!real(r) || r.ca == null || r.d < from) continue
    const o = m.get(r.c) ?? { n: 0, s: 0 }
    m.set(r.c, { n: o.n + r.n, s: o.s + Number(r.ca) * r.n })
  }
  return new Map([...m].map(([c, o]) => [c, { n: o.n, avg: Math.round(o.s / o.n) }]))
}

/** Bảng gậy: carry ở sân tập bên cạnh cự ly đo GPS trên sân. */
export function clubLines(holes: Hole[], rows: RangeRow[], today: string): ClubLine[] {
  const course = new Map(clubStats(holes).map((c) => [c.club, c]))
  const range = carries(rows, today)
  const names = [...new Set([...Object.keys(CODE), ...course.keys()])]
  return names.map((club): ClubLine => {
    const a = range.get(CODE[club] ?? '')
    const b = course.get(club)
    return { club, range: a?.avg ?? null, rangeN: a?.n ?? 0, course: b?.avg ?? null, courseN: b?.n ?? 0, max: b?.max ?? null }
  }).filter((x) => x.rangeN || x.courseN)
}

export interface PlanItem { club: string | null; /** yard, 0 = không đặt mục tiêu */ tg: number; balls: number; /** hôm nay đã đánh, đã vào */ n: number; hits: number }
export interface Plan { mode: 'measure' | 'aim' | 'focus'; bands: Band[]; items: PlanItem[] }

const TARGETS: Partial<Record<Band, number[]>> = { a1: [110, 125, 140], a2: [160, 175, 190], s3: [40, 60, 80], gF: [15, 25], gR: [15, 25] }
const WEDGES = ['pw', 'gw', 'sw', 'lw']
const MEASURE = ['sw', 'pw', 'i9', 'i7', 'h5', 'w5', 'dr']
const round5 = (x: number) => Math.round(x / 5) * 5

/**
 * Bài tập hôm nay. Chưa biết cự ly gậy: đo cự ly. Đã biết mà chưa có vòng nào: đánh vào mục tiêu đúng bằng cự ly của mình.
 * Đã có vòng: tập nhóm cú mất nhiều gậy nhất mà sân tập làm được (putt và bẫy cát thì không).
 * Cự ly lấy từ các buổi trước, không lấy hôm nay, để bài không đổi giữa buổi.
 */
export function rangePlan(rows: RangeRow[], focus: Focus[], today: string): Plan {
  const known = [...carries(rows.filter((r) => r.d < today), today)].filter(([, v]) => v.n >= 3).map(([c, v]) => ({ c, y: v.avg }))
  const mine = rows.filter((r) => r.d === today && real(r))
  const item = (club: string | null, tg: number, balls: number): PlanItem => {
    const hit = mine.filter((r) => (club == null || r.c === club) && (tg === 0 || (Number(r.tg) > 0 && Math.abs(Number(r.tg) - tg) <= Math.max(3, tg * 0.05))))
    const sum = (k: 'n' | 'h') => hit.reduce((a, r) => a + r[k], 0)
    return { club, tg, balls, n: sum('n'), hits: sum('h') }
  }
  const near = (tg: number) => [...known].filter((k) => k.c !== 'dr').sort((a, b) => Math.abs(a.y - tg) - Math.abs(b.y - tg))[0]
  const items: PlanItem[] = []
  const bands: Band[] = []
  for (const { band } of focus) {
    if (bands.length === 2) break
    let list: PlanItem[] = []
    if (band === 'tee') {
      const dr = known.find((k) => k.c === 'dr')
      list = [item('dr', dr ? round5(dr.y) : 0, 10)]
    } else if (band === 'a3') {
      const long = known.filter((k) => /^[wh]/.test(k.c)).sort((a, b) => b.y - a.y)[0]
      if (long) list = [item(long.c, round5(long.y), 10)]
    } else {
      for (const tg of TARGETS[band] ?? []) {
        const k = band === 'a1' || band === 'a2' ? near(tg) : known.filter((x) => WEDGES.includes(x.c)).sort((a, b) => a.y - b.y).find((x) => x.y >= tg)
        // Mục tiêu xa hơn hẳn cự ly mọi gậy đã đo thì bỏ
        if (k && (band === 'a1' || band === 'a2') && Math.abs(k.y - tg) > 15) continue
        list.push(item(k?.c ?? null, tg, 10))
      }
    }
    if (!list.length) continue
    bands.push(band)
    items.push(...list.slice(0, bands.length === 1 ? 3 : 2))
  }
  if (items.length) return { mode: 'focus', bands, items }
  if (known.length >= 3) {
    const sorted = [...known].sort((a, b) => a.y - b.y)
    const pick = [...new Set([0, 1, 2, 3].map((i) => sorted[Math.round((i * (sorted.length - 1)) / 3)]))]
    return { mode: 'aim', bands: [], items: pick.map((k) => item(k.c, round5(k.y), 10)) }
  }
  return { mode: 'measure', bands: [], items: MEASURE.map((c) => item(c, 0, 5)) }
}
