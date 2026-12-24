/**
 * Khoảng cách trong thẻ tee shot, approach, pitch (level 10–20) theo tuổi và giới tính (anh Long, 24/12/2026).
 * Bảng gốc trong CSDL viết cho người lớn (level 17: phát bóng 180 y). Bạn dưới 18 tuổi dùng mức vừa tuổi, không bao giờ xa hơn bảng gốc.
 *
 * Cơ sở: độ dài sân 18 hố U.S. Kids Golf đặt cho từng tuổi ở giải World / World Teen (tournaments.uskidsgolf.com/node/471177 và /node/47),
 * chia 28 (công thức "độ dài sân = quãng driver × 28") ra quãng driver của level 20. Các level 10–19 chia đều từ 40% mức đó lên.
 * Approach 64% và pitch 45% quãng driver là mức tạm của VN Centre (khoảng gậy sắt 7 và wedge), chỉnh theo thực tế.
 */
import type { Challenge } from './junior'

type Sex = 'male' | 'female'
/** Độ dài sân 18 hố (yard) theo tuổi; 6 = từ 6 tuổi trở xuống, 15 = 15–17 tuổi. */
export const COURSE_YARDS: Record<Sex, Record<number, number>> = {
  male: { 6: 3000, 7: 3600, 8: 4200, 9: 4700, 10: 5200, 11: 5700, 12: 6000, 13: 6200, 14: 6500, 15: 7000 },
  female: { 6: 3000, 7: 3000, 8: 3600, 9: 4200, 10: 4600, 11: 5000, 12: 5400, 13: 5700, 14: 5900, 15: 6100 },
}
const SHARE: Partial<Record<string, number>> = { tee: 1, approach: 0.64, pitch: 0.45 }
const round5 = (n: number) => Math.max(5, Math.round(n / 5) * 5)

export function ageOn(dob: string | null | undefined, today: string): number | null {
  if (!dob) return null
  const age = Number(today.slice(0, 4)) - Number(dob.slice(0, 4)) - (today.slice(5) < dob.slice(5, 10) ? 1 : 0)
  return age >= 0 ? age : null
}

/** Quãng driver tham chiếu của level 20. Chưa ghi giới tính: lấy trung bình nam và nữ. */
function topDriver(age: number, gender: string | null | undefined) {
  const a = Math.min(15, Math.max(6, age))
  const y = gender === 'male' || gender === 'female' ? COURSE_YARDS[gender][a] : (COURSE_YARDS.male[a] + COURSE_YARDS.female[a]) / 2
  return y / 28
}

export function ageYards(area: string, level: number, base: number, age: number | null, gender?: string | null): number {
  const share = SHARE[area]
  if (!share || age == null || age >= 18 || level < 10 || level > 20) return base
  const tee = topDriver(age, gender) * (0.4 + 0.06 * (level - 10))
  return Math.min(base, round5(tee * share))
}

export interface Learner { date_of_birth?: string | null; gender?: string | null }
const YARDS = /\d+(?= ?y\b)/

/** Thẻ với khoảng cách theo tuổi; `base` là mức gốc khi có đổi. */
export function forLearner<C extends Pick<Challenge, 'area' | 'level_number' | 'parts'>>(c: C, who: Learner | null | undefined, today: string): C & { adjusted?: { age: number; base: number } } {
  const age = ageOn(who?.date_of_birth, today)
  if (age == null || c.level_number == null || !SHARE[c.area]) return c
  let base = 0
  const parts = c.parts.map((p) => {
    const m = YARDS.exec(p.label_vi)
    if (!m) return p
    const y = ageYards(c.area, c.level_number!, Number(m[0]), age, who?.gender)
    if (y === Number(m[0])) return p
    base = Number(m[0])
    return { ...p, label_vi: p.label_vi.replace(YARDS, String(y)) }
  })
  return base ? { ...c, parts, adjusted: { age, base } } : c
}

/** Anh Long chốt 24/12/2026: quãng trên thẻ tee shot là total (cả lăn), carry = total − 20 yard. Xét đạt theo total. */
export const ROLL_YARDS = 20
export function withCarry<C extends Pick<Challenge, 'area' | 'level_number' | 'parts'>>(c: C, lang: 'vi' | 'en'): C {
  if (c.area !== 'tee' || c.level_number == null || c.level_number < 10) return c
  return {
    ...c,
    parts: c.parts.map((p) => {
      const m = YARDS.exec(p.label_vi)
      const carry = m ? Number(m[0]) - ROLL_YARDS : 0
      return carry > 0 ? { ...p, label_vi: lang === 'en' ? `Total ${m![0]} y or more, carry about ${carry} y` : `${p.label_vi} (total), carry khoảng ${carry} y` } : p
    }),
  }
}

/** Bài trong thư viện ghi khoảng cách cho người lớn: mã bài → các số cần đổi. */
const DRILL_YARDS: Partial<Record<string, number[]>> = { routine: [100, 125, 150], green: [50, 125], pitch3: [30, 40, 50] }
const DRILL_TEXT = ['title_vi', 'title_en', 'goal_vi', 'goal_en', 'steps', 'steps_en'] as const

/** Bài tập với khoảng cách theo tuổi: thu nhỏ theo tỉ lệ quãng driver của tuổi so với người lớn (250 y). */
export function drillForLearner<D extends { code: string }>(d: D, who: Learner | null | undefined, today: string): D {
  const list = DRILL_YARDS[d.code]
  const age = ageOn(who?.date_of_birth, today)
  if (!list || age == null || age >= 18) return d
  const ratio = Math.min(1, topDriver(age, who?.gender) / 250)
  const swap = (s: string) => s.replace(/\d+/g, (n) => (list.includes(Number(n)) ? String(round5(Number(n) * ratio)) : n))
  const r = { ...d } as Record<string, unknown>
  for (const f of DRILL_TEXT) {
    const v = r[f]
    if (typeof v === 'string') r[f] = swap(v)
    else if (Array.isArray(v)) r[f] = v.map((x) => (typeof x === 'string' ? swap(x) : x))
  }
  return r as D
}
