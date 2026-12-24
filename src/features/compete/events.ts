/** Lịch giải (golftre_items) và luật ghép nhóm tuổi — không gọi máy chủ. */
export interface UpcomingEvent {
  name: string
  date: string | null          // YYYY-MM-DD; null: chưa chốt ngày
  when_text: string | null
  scope: 'vn' | 'kv' | 'tg' | null
  place: string | null
  age_text: string | null
  how: 'open' | 'inv' | 'vga' | null
  join_text: string | null
  deadline: string | null
  fee: string | null
  link: string | null
}
export const DIVISIONS = [9, 11, 13, 15, 18, 21] as const
export type Division = (typeof DIVISIONS)[number]
export type Fit = 'yes' | 'no' | 'unknown'

/** Bảng của VĐV theo năm thi đấu trừ năm sinh, như VGA Junior Tour (sinh 2016: 2025 đánh U9, 2026 đánh U11). */
export function divisionFor(birthYear: number | null, eventYear: number): Division | null {
  if (birthYear == null) return null
  const age = eventYear - birthYear
  return age < 0 ? null : (DIVISIONS.find((d) => age <= d) ?? null)
}

/** Giải có nhóm tuổi này không? 'unknown': ban tổ chức chưa công bố, hoặc ghi chung chung ("Junior quốc tế"). */
export function fitsDivision(ageText: string | null, div: Division): Fit {
  const s = (ageText ?? '').normalize('NFC')
  const lo = DIVISIONS[DIVISIONS.indexOf(div) - 1] ?? 0
  const overlap = (a: number, b: number) => a <= div && b > lo
  const uRange = s.match(/U(\d+)\s*[–-]\s*U(\d+)/)
  if (uRange) return div >= Number(uRange[1]) && div <= Number(uRange[2]) ? 'yes' : 'no'
  const us = [...s.matchAll(/U(\d+)/g)].map((m) => Number(m[1]))
  if (us.length) return us.some((u) => u === div || u === div + 1) ? 'yes' : 'no'
  const under = s.match(/(\d+) tuổi trở xuống đến \d+\s*[–-]\s*(\d+)/)
  if (under) return overlap(0, Number(under[2])) ? 'yes' : 'no'
  const max = s.match(/Dưới (\d+) tuổi/i)
  if (max) return overlap(0, Number(max[1]) - 1) ? 'yes' : 'no'
  const ranges = [...s.matchAll(/(\d+)\s*[–-]\s*(\d+)\s*tuổi/g)]
  if (ranges.length) return ranges.some((m) => overlap(Number(m[1]), Number(m[2]))) ? 'yes' : 'no'
  return 'unknown'
}

/** Giải dành cho người lớn nghiệp dư: không gợi ý khi lọc theo bảng tuổi trẻ. */
export const isAmateurOpen = (ageText: string | null) => /nghiệp dư/i.test(ageText ?? '')

export function splitByFit(list: UpcomingEvent[], div: Division | null) {
  if (!div) return { fit: list, unknown: [] as UpcomingEvent[] }
  const fit: UpcomingEvent[] = []
  const unknown: UpcomingEvent[] = []
  for (const e of list) {
    const f = fitsDivision(e.age_text, div)
    if (f === 'yes') fit.push(e)
    else if (f === 'unknown' && !isAmateurOpen(e.age_text)) unknown.push(e)
  }
  return { fit, unknown }
}
