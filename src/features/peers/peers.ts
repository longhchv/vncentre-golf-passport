/**
 * So với bạn cùng tuổi trên thế giới (anh Long, 24/12/2026): tuổi, chiều cao, cân nặng, quãng từng gậy.
 * Quãng gậy là total (cả lăn), tính bằng yard.
 */
import { COURSE_YARDS } from '@/features/training/ageDistance'
import { WHO, type Lms } from './who'

export type Sex = 'male' | 'female'
export interface Age { years: number; months: number; exact: boolean; decimal: number }

/** Tuổi tính đến hôm nay. Chỉ có năm sinh thì ước lượng giữa năm. */
export function ageFrom(dob: string | null | undefined, birthYear: number | null | undefined, today: string): Age | null {
  const from = dob ?? (birthYear ? `${birthYear}-07-01` : null)
  if (!from) return null
  const [y, m, d] = from.slice(0, 10).split('-').map(Number)
  const [ty, tm, td] = today.split('-').map(Number)
  const total = (ty - y) * 12 + (tm - m) - (td < d ? 1 : 0)
  if (total < 0) return null
  return { years: Math.floor(total / 12), months: total % 12, exact: Boolean(dob), decimal: total / 12 }
}

// ---------------------------------------------------------------- chiều cao, cân nặng (WHO 5–19 tuổi)

function lms(kind: 'height' | 'bmi', sex: Sex, age: number): Lms | null {
  if (age < 5 || age > 19) return null
  const rows = WHO[kind][sex]
  const x = (age - 5) * 2
  const i = Math.min(rows.length - 2, Math.floor(x))
  const f = x - i
  return [0, 1, 2].map((k) => rows[i][k] + (rows[i + 1][k] - rows[i][k]) * f) as Lms
}
const atZ = ([L, M, S]: Lms, z: number) => M * Math.pow(1 + L * S * z, 1 / L)
const zOf = ([L, M, S]: Lms, v: number) => (Math.pow(v / M, L) - 1) / (L * S)

/** Tỉ lệ phần trăm bạn cùng tuổi thấp hơn mức này (phân phối chuẩn). */
export function percentile(z: number) {
  const t = 1 / (1 + 0.2316419 * Math.abs(z))
  const p = 0.3989423 * Math.exp((-z * z) / 2) * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))))
  return Math.min(99, Math.max(1, Math.round((z > 0 ? 1 - p : p) * 100)))
}

export type Band = 'muchLow' | 'low' | 'mid' | 'high' | 'muchHigh'
const bandOf = (z: number): Band => (z < -2 ? 'muchLow' : z < -1 ? 'low' : z <= 1 ? 'mid' : z <= 2 ? 'high' : 'muchHigh')

export interface Scale { marks: [number, number, number, number, number]; band: Band | null; percent: number | null; z: number | null }
export function heightScale(sex: Sex, age: number, cm: number | null): Scale | null {
  const p = lms('height', sex, age)
  if (!p) return null
  const z = cm ? zOf(p, cm) : null
  return { marks: [-2, -1, 0, 1, 2].map((k) => Math.round(atZ(p, k))) as Scale['marks'], band: z == null ? null : bandOf(z), percent: z == null ? null : percentile(z), z }
}

/** Cân nặng hợp với chiều cao hiện tại: ngưỡng BMI của WHO (gầy < −2, thừa cân > +1, béo phì > +2) đổi ra kg. Cần có chiều cao. */
export type WeightBand = 'under' | 'ok' | 'over' | 'muchOver'
export function weightScale(sex: Sex, age: number, cm: number | null, kg: number | null) {
  const p = lms('bmi', sex, age)
  if (!p || !cm) return null
  const m2 = (cm / 100) ** 2
  const at = (z: number) => Math.round(atZ(p, z) * m2 * 2) / 2
  const z = kg ? zOf(p, kg / m2) : null
  const band: WeightBand | null = z == null ? null : z < -2 ? 'under' : z <= 1 ? 'ok' : z <= 2 ? 'over' : 'muchOver'
  return { low: at(-2), mid: at(0), high: at(1), veryHigh: at(2), band }
}

// ---------------------------------------------------------------- quãng từng gậy

/** Tỉ lệ quãng từng gậy so với driver, theo bảng cho tốc độ gậy 70 mph (gần mức các bạn nhỏ thi đấu). Gậy 3, 5 hybrid nội suy. */
export const CLUBS = [
  ['dr', 1], ['3w', 0.83], ['5w', 0.8], ['h3', 0.8], ['h4', 0.78], ['h5', 0.74], ['5i', 0.67], ['6i', 0.64], ['7i', 0.61], ['8i', 0.56], ['9i', 0.53],
  ['pw', 0.47], ['gw', 0.42], ['sw', 0.36], ['lw', 0.28],
] as const
export type Club = (typeof CLUBS)[number][0]

/**
 * Quãng driver trung bình (total) của các bạn đi thi đấu quốc tế, từ 6 tuổi.
 * Nữ: độ dài sân U.S. Kids Golf theo tuổi chia 28 (10 tuổi: 164; số đo TrackMan ở giải U.S. Kids được phụ huynh công bố: 161–165).
 * Nam: cũng công thức đó nhân 0,94 để khớp ước lượng của người theo dõi giải (10 tuổi: 170–180; 12 tuổi: 190–200).
 */
export function averageDriver(sex: Sex, age: number): number | null {
  if (age < 6 || age >= 19) return null
  const at = (a: number) => (COURSE_YARDS[sex][Math.min(15, Math.max(6, a))] / 28) * (sex === 'male' ? 0.94 : 1)
  const x = age - 0.5
  const lo = Math.floor(x)
  return at(lo) + (at(lo + 1) - at(lo)) * (x - lo)
}

export type Reach = 'short' | 'average' | 'long' | 'veryLong'
/** Dưới 85% mức trung bình: ngắn; đến 110%: trung bình; đến 125%: xa; hơn nữa: rất xa. */
export const REACH = { from: 0.85, long: 1.1, veryLong: 1.25 }
const r5 = (n: number) => Math.round(n / 5) * 5
export function clubRow(sex: Sex, age: number, club: Club, yards: number | null) {
  const d = averageDriver(sex, age)
  if (!d) return null
  const avg = d * CLUBS.find((c) => c[0] === club)![1]
  const row = { from: r5(avg * REACH.from), avg: r5(avg), long: r5(avg * REACH.long), veryLong: r5(avg * REACH.veryLong) }
  const reach: Reach | null = yards == null ? null : yards < row.from ? 'short' : yards < row.long ? 'average' : yards < row.veryLong ? 'long' : 'veryLong'
  return { ...row, reach }
}

/** Cú phát bóng xa nhất ở chung kết Drive, Chip and Putt (Augusta National, Mỹ) theo nhóm tuổi: drivechipandputt.com/national-finals-records. */
const DCP: Record<Sex, [number, number, number, number][]> = {
  male: [[7, 9, 241.2, 2021], [10, 11, 249.8, 2021], [12, 13, 276.9, 2017], [14, 15, 304.7, 2017]],
  female: [[7, 9, 205.9, 2021], [10, 11, 237.3, 2021], [12, 13, 258.2, 2021], [14, 15, 264.8, 2024]],
}
export function longestDrive(sex: Sex, years: number) {
  const r = DCP[sex].find(([a, b]) => years >= a && years <= b)
  return r ? { from: r[0], to: r[1], yards: Math.round(r[2]), year: r[3] } : null
}

export interface Star { age: number; vi: string; en: string; url: string; source: string }
/** Vài mốc của golfer nổi tiếng khi còn nhỏ, chỉ lấy điều báo đã đăng. */
export const STARS: Star[] = [
  { age: 8, vi: 'Rory McIlroy là hội viên chính thức nhỏ tuổi nhất của Holywood Golf Club.', en: 'Rory McIlroy was the youngest full member of Holywood Golf Club.', url: 'https://www.irishamerica.com/2012/03/rory-mcilroy-becomes-number-one/', source: 'Irish America' },
  { age: 10, vi: 'Tiger Woods cao khoảng 1,45 m, nặng 37 kg và đã hai lần vô địch Junior World nhóm 10 tuổi trở xuống.', en: 'Tiger Woods was about 1.45 m and 37 kg, and had won the Junior World 10-and-under title twice.', url: 'https://archive.seattletimes.com/archive/19900902/1090914/at-14-tiger-woods-is-tiger-with-capital-tee', source: 'Seattle Times' },
  { age: 11, vi: 'Rory McIlroy đánh bằng par trên sân par 69 của câu lạc bộ mình.', en: 'Rory McIlroy was shooting level par on his club’s par-69 course.', url: 'https://www.irishamerica.com/2012/03/rory-mcilroy-becomes-number-one/', source: 'Irish America' },
  { age: 14, vi: 'Tiger Woods phát bóng 310 yard trong một cuộc thi đánh xa.', en: 'Tiger Woods hit a 310-yard drive in a long-driving contest.', url: 'https://archive.seattletimes.com/archive/19900902/1090914/at-14-tiger-woods-is-tiger-with-capital-tee', source: 'Seattle Times' },
  { age: 14, vi: 'Lydia Ko vô địch NSW Open ở Sydney, một giải chuyên nghiệp.', en: 'Lydia Ko won the NSW Open in Sydney, a professional event.', url: 'https://thegentlewoman.co.uk/library/lydia-ko', source: 'The Gentlewoman' },
]
/** Mốc cùng tuổi, không có thì mốc kế tiếp gần nhất. */
export function starsFor(years: number): Star[] {
  const same = STARS.filter((s) => s.age === years)
  if (same.length) return same
  const next = STARS.find((s) => s.age > years)
  return next && next.age - years <= 3 ? STARS.filter((s) => s.age === next.age) : []
}
