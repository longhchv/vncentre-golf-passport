/**
 * Đường ra sân cho bạn mới chơi và gợi ý nên tập gì trước (anh Long, 24/12/2026).
 * Bậc 1–3 theo Operation 36: 9 hố từ 25, 50, 100 yard, đạt 36 gậy thì lên bậc (operation36.golf/how-it-works).
 * 9 hố trước, 18 hố sau: American Development Model của PGA of America (pga.com/adm/learn-to-play).
 * Số gậy của bậc 4–7 là mức VN Centre đặt, chỉnh theo thực tế.
 */
import { COURSE_YARDS } from '@/features/training/ageDistance'
import { benchmark, roundStats, type Benchmark, type HoleRow } from '@/features/training/stats'
import { averageDriver, clubRow, CLUBS, type Club, type Sex } from './peers'

export const STEPS = 7
/** Độ dài sân 18 hố vừa sức: quãng driver × 28, không dài hơn sân thi đấu của tuổi. Chưa có driver: chưa tính được. */
export function courseFor(sex: Sex, years: number, driver: number | null) {
  const age = COURSE_YARDS[sex][Math.min(15, Math.max(6, years))]
  const own = driver == null ? null : Math.min(age, Math.max(1000, Math.round((driver * 28) / 100) * 100))
  return { age, own, own9: own == null ? null : Math.round(own / 200) * 100 }
}

export type Focus =
  | { kind: 'club'; club: Club; yards: number; goal: number }
  | { kind: 'stat'; stat: Benchmark['stat']; value: number; goal: number }
/** Tối đa 3 việc nên tập trước, thiếu nhiều nhất xếp trên. Mỗi nhóm gậy chỉ nêu một gậy để không lặp. Thiếu 10% quãng, 10 điểm % hay 2 putt tính như nhau. */
const GROUP: Record<Club, string> = { dr: 'wood', '3w': 'wood', '5w': 'wood', h3: 'wood', h4: 'wood', h5: 'wood', '5i': 'iron', '6i': 'iron', '7i': 'iron', '8i': 'iron', '9i': 'iron', pw: 'wedge', gw: 'wedge', sw: 'wedge', lw: 'wedge' }
export function focusOf(sex: Sex, age: number, clubs: Partial<Record<Club, number>>, rounds: { holes: HoleRow[] }[], marks: Benchmark[], hcp: number | null): Focus[] {
  const found: { gap: number; group: string; f: Focus }[] = []
  if (averageDriver(sex, age)) for (const [c] of CLUBS) {
    const y = clubs[c]
    const r = y == null ? null : clubRow(sex, age, c, y)
    if (r?.reach === 'short') found.push({ gap: (r.from - y!) / r.from / 0.1, group: GROUP[c], f: { kind: 'club', club: c, yards: y!, goal: r.from } })
  }
  const holes = rounds.slice(0, 5).flatMap((r) => r.holes)
  if (hcp != null && holes.length >= 9) {
    const s = roundStats(holes)
    const now: [Benchmark['stat'], number | null, boolean][] = [['fir_pct', s.firPct, true], ['gir_pct', s.girPct, true], ['scramble_pct', s.scramblePct, true], ['putts_per_18', s.putts18 || null, false], ['three_putt_pct', s.threePuttPct, false]]
    for (const [stat, value, more] of now) {
      const goal = benchmark(marks, stat, hcp)
      if (value == null || goal == null || goal <= 0) continue
      const gap = (more ? goal - value : value - goal) / (stat === 'putts_per_18' ? 2 : 10)
      if (gap > 0.5) found.push({ gap, group: stat, f: { kind: 'stat', stat, value, goal } })
    }
  }
  const seen = new Set<string>()
  return found.sort((a, b) => b.gap - a.gap).filter((x) => !seen.has(x.group) && seen.add(x.group)).slice(0, 3).map((x) => x.f)
}
