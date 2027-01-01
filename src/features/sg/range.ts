import type { RangeRow } from '@/features/game/rangeHistory'
import type { Hole } from './engine'
import { clubStats } from './gps'
import { carries } from './plan'

/**
 * Nối với Driving Range của VN Centre Golf Simulator (spec 40): buổi tập đã lên mã VNC ở game_range.
 * Từ sân tập: carry từng gậy đặt cạnh cự ly đo trên sân. Từ sân thật: nhóm cú mất nhiều gậy thành bài tập có gậy, mục tiêu, số quả.
 */
const CODE: Record<string, string> = {
  Driver: 'dr', '3W': 'w3', '5W': 'w5', '4H': 'h4', '5H': 'h5', '4i': 'i4', '5i': 'i5', '6i': 'i6', '7i': 'i7', '8i': 'i8', '9i': 'i9', PW: 'pw', GW: 'gw', SW: 'sw', LW: 'lw',
}
export interface ClubLine { club: string; range: number | null; rangeN: number; course: number | null; courseN: number; max: number | null }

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
