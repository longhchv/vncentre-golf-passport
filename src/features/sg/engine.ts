/**
 * Bộ máy tính Strokes Gained. Hàm thuần, không phụ thuộc giao diện.
 * Thước đo: số gậy trung bình để kết thúc hố của PGA TOUR (Broadie 2011, Bảng 9, ShotLink 2003–2010).
 * Putt: số putt kỳ vọng theo cự ly, khớp các mốc cùng bài báo (8 ft = 1,50; 16 ft = 1,80; 33 ft = 2,00).
 */
export type Lie = 'T' | 'F' | 'R' | 'S' | 'X'
/** Điểm GPS: y vĩ độ, x kinh độ, e sai số (mét) */
export interface Pt { y: number; x: number; e: number }
export interface Pos {
  lie: Lie
  /** còn cách cờ, yard */
  d: number | null
  /** gậy phạt của cú đưa bóng tới đây */
  pen?: number
  /** chỗ bóng nằm */
  g?: Pt
  /** gậy dùng cho cú đánh từ đây */
  c?: string
  /** 1 = d do GPS tự điền */
  a?: 1
}
export interface Hole {
  par: number
  /** yard */
  len: number | null
  pos: Pos[]
  /** null: chưa xong; false: vào lỗ từ ngoài green */
  onGreen: boolean | null
  /** putt đầu, feet */
  fp: number | null
  putts: number
  /** điểm phát bóng, gậy phát bóng, chỗ bóng lên green, cờ */
  g?: Pt
  c?: string
  gg?: Pt
  pin?: Pt
  /** 1 = chiều dài hố do GPS tự điền (đường thẳng tee tới cờ) */
  lenA?: 1
}
export type Cat = 'tee' | 'app' | 'short' | 'putt'
export type Area = 'long' | 'short' | 'putt'
export type Key = Cat | 'long' | 'total'
export type Band = 'tee' | 'a1' | 'a2' | 'a3' | 's3' | 'gF' | 'gR' | 'gS' | 'p0' | 'p1' | 'p2'

// yard → [tee, fairway, rough, cát, khó đánh]; null = bảng gốc không có
const T: [number, number | null, number, number, number, number][] = [
  [10, null, 2.18, 2.34, 2.43, 3.45], [20, null, 2.4, 2.59, 2.53, 3.51], [30, null, 2.52, 2.7, 2.66, 3.57],
  [40, null, 2.6, 2.78, 2.82, 3.71], [50, null, 2.66, 2.87, 2.92, 3.79], [60, null, 2.7, 2.91, 3.15, 3.83],
  [70, null, 2.72, 2.93, 3.21, 3.84], [80, null, 2.75, 2.96, 3.24, 3.84], [90, null, 2.77, 2.99, 3.24, 3.82],
  [100, 2.92, 2.8, 3.02, 3.23, 3.8], [120, 2.99, 2.85, 3.08, 3.21, 3.78], [140, 2.97, 2.91, 3.15, 3.22, 3.8],
  [160, 2.99, 2.98, 3.23, 3.28, 3.81], [180, 3.05, 3.08, 3.31, 3.4, 3.82], [200, 3.12, 3.19, 3.42, 3.55, 3.87],
  [220, 3.17, 3.32, 3.53, 3.7, 3.92], [240, 3.25, 3.45, 3.64, 3.84, 3.97], [260, 3.45, 3.58, 3.74, 3.93, 4.03],
  [280, 3.65, 3.69, 3.83, 4.0, 4.1], [300, 3.71, 3.78, 3.9, 4.04, 4.2], [320, 3.79, 3.84, 3.95, 4.12, 4.31],
  [340, 3.86, 3.88, 4.02, 4.26, 4.44], [360, 3.92, 3.95, 4.11, 4.41, 4.56], [380, 3.96, 4.03, 4.21, 4.55, 4.66],
  [400, 3.99, 4.11, 4.3, 4.69, 4.75], [420, 4.02, 4.19, 4.4, 4.83, 4.84], [440, 4.08, 4.27, 4.49, 4.97, 4.94],
  [460, 4.17, 4.34, 4.58, 5.11, 5.03], [480, 4.28, 4.42, 4.68, 5.25, 5.13], [500, 4.41, 4.5, 4.77, 5.4, 5.22],
  [520, 4.54, 4.58, 4.87, 5.54, 5.32], [540, 4.65, 4.66, 4.96, 5.68, 5.41], [560, 4.74, 4.74, 5.06, 5.82, 5.51],
  [580, 4.79, 4.82, 5.15, 5.96, 5.6], [600, 4.82, 4.89, 5.25, 6.1, 5.7],
]
const P: [number, number][] = [[1, 1], [3, 1.04], [5, 1.23], [8, 1.5], [10, 1.61], [15, 1.78], [20, 1.87], [30, 1.98], [40, 2.06], [60, 2.2]]
const COL: Record<Lie, number> = { T: 1, F: 2, R: 3, S: 4, X: 5 }

/** Nội suy đường thẳng; dưới mốc nhỏ nhất giữ nguyên, trên mốc lớn nhất kéo dài theo độ dốc cuối. */
function interp(p: [number, number][], x: number) {
  if (x <= p[0][0]) return p[0][1]
  let i = p.findIndex(([d]) => x <= d)
  if (i < 0) i = p.length - 1
  const [a, b] = [p[i - 1], p[i]]
  return a[1] + ((b[1] - a[1]) * (x - a[0])) / (b[0] - a[0])
}
const curve = (col: number) => T.filter((r) => r[col] != null).map((r) => [r[0], r[col]] as [number, number])
const CURVES = [0, 1, 2, 3, 4, 5].map((c) => (c ? curve(c) : []))

/** Số gậy kỳ vọng. Ngoài green: yard; trên green ('G'): feet. Tee dưới 100 yard dùng cột fairway. */
export function expected(lie: Lie | 'G', dist: number) {
  if (!(dist > 0)) return 0
  if (lie === 'G') return interp(P, dist)
  return interp(CURVES[lie === 'T' && dist < 100 ? COL.F : COL[lie]], dist)
}
export const r2 = (x: number) => Math.round(x * 100) / 100

export interface Shot { n: number; cat: Cat; lie: Lie | 'G'; d: number; pen: number; sg: number; putts?: number; band: Band }
export interface HoleCalc { strokes: number; putts: number; pens: number; toPar: number; shots: Shot[]; sg: Record<Key, number>; stats: Stats }
export interface Stats { firAtt: number; firHit: number; gir: number; scrAtt: number; scr: number; puttHoles: number; threePutt: number }
const KEYS: Key[] = ['tee', 'app', 'short', 'putt', 'long', 'total']
const zero = () => ({ tee: 0, app: 0, short: 0, putt: 0, long: 0, total: 0 }) as Record<Key, number>
const zstat = (): Stats => ({ firAtt: 0, firHit: 0, gir: 0, scrAtt: 0, scr: 0, puttHoles: 0, threePutt: 0 })

function bandOf(cat: Cat, lie: Lie | 'G', d: number): Band {
  if (cat === 'tee') return 'tee'
  if (cat === 'putt') return d <= 6 ? 'p0' : d <= 21 ? 'p1' : 'p2'
  if (cat === 'app') return d <= 150 ? 'a1' : d <= 200 ? 'a2' : 'a3'
  if (lie === 'S' && d <= 50) return 'gS'
  if (d > 30) return 's3'
  return lie === 'R' || lie === 'X' ? 'gR' : 'gF'
}
export const BAND_AREA: Record<Band, Area> = { tee: 'long', a1: 'long', a2: 'long', a3: 'long', s3: 'short', gF: 'short', gR: 'short', gS: 'short', p0: 'putt', p1: 'putt', p2: 'putt' }
export const BANDS = Object.keys(BAND_AREA) as Band[]

export function holeDone(h: Hole | null | undefined): h is Hole & { len: number } {
  if (!h || !(Number(h.len) > 0) || h.par < 3 || h.pos.some((p) => !(Number(p.d) > 0))) return false
  return h.onGreen ? Number(h.fp) > 0 && h.putts >= 1 : h.onGreen === false
}

/**
 * Mảng theo Broadie: tee = cú phát hố par 4, 5; app = cú khác xuất phát trên 100 yard; short = từ 100 yard trở xuống, ngoài green;
 * putt = trên green. Gậy dài (long) = tee + app.
 */
export function calcHole(h: Hole): HoleCalc {
  const starts: Pos[] = [{ lie: 'T', d: h.len }, ...h.pos]
  const sum = zero()
  const shots: Shot[] = []
  let strokes = 0
  let pens = 0
  starts.forEach((s, i) => {
    const nx = starts[i + 1]
    const d = Number(s.d)
    const pen = nx?.pen ?? 0
    const end = nx ? expected(nx.lie, Number(nx.d)) : h.onGreen ? expected('G', Number(h.fp)) : 0
    const cat: Cat = s.lie === 'T' && h.par >= 4 ? 'tee' : d > 100 ? 'app' : 'short'
    const sg = expected(s.lie, d) - end - 1 - pen
    sum[cat] += sg
    strokes += 1 + pen
    pens += pen
    shots.push({ n: i + 1, cat, lie: s.lie, d, pen, sg: r2(sg), band: bandOf(cat, s.lie, d) })
  })
  const putts = h.onGreen ? h.putts : 0
  if (putts > 0) {
    const fp = Number(h.fp)
    sum.putt = expected('G', fp) - putts
    strokes += putts
    shots.push({ n: starts.length + 1, cat: 'putt', lie: 'G', d: fp, pen: 0, sg: r2(sum.putt), putts, band: bandOf('putt', 'G', fp) })
  }
  sum.long = sum.tee + sum.app
  sum.total = sum.long + sum.short + sum.putt
  const sg = Object.fromEntries(KEYS.map((k) => [k, r2(sum[k])])) as Record<Key, number>
  const gir = strokes - putts <= h.par - 2
  const first = h.pos[0]
  const stats: Stats = {
    firAtt: h.par >= 4 ? 1 : 0, firHit: h.par >= 4 && (!first || first.lie === 'F') ? 1 : 0, gir: gir ? 1 : 0,
    scrAtt: gir ? 0 : 1, scr: !gir && strokes <= h.par ? 1 : 0, puttHoles: h.onGreen ? 1 : 0, threePutt: putts >= 3 ? 1 : 0,
  }
  return { strokes, putts, pens, toPar: strokes - h.par, shots, sg, stats }
}

export interface RoundCalc { played: number; strokes: number; par: number; toPar: number; putts: number; pens: number; sg: Record<Key, number>; per18: Record<Key, number>; bands: Partial<Record<Band, { n: number; sg: number }>>; holes: (HoleCalc | null)[]; stats: Stats }
/** Cả vòng. Hố chưa nhập đủ thì bỏ qua; per18 quy về 18 hố. */
export function calcRound(holes: Hole[]): RoundCalc {
  const out: RoundCalc = { played: 0, strokes: 0, par: 0, toPar: 0, putts: 0, pens: 0, sg: zero(), per18: zero(), bands: {}, holes: [], stats: zstat() }
  for (const h of holes) {
    if (!holeDone(h)) { out.holes.push(null); continue }
    const c = calcHole(h)
    out.holes.push(c)
    out.played++
    out.strokes += c.strokes
    out.par += h.par
    out.putts += c.putts
    out.pens += c.pens
    for (const k of KEYS) out.sg[k] += c.sg[k]
    for (const k of Object.keys(out.stats) as (keyof Stats)[]) out.stats[k] += c.stats[k]
    for (const s of c.shots) { const b = (out.bands[s.band] ??= { n: 0, sg: 0 }); b.n++; b.sg += s.sg }
  }
  out.toPar = out.strokes - out.par
  for (const k of KEYS) { out.sg[k] = r2(out.sg[k]); out.per18[k] = out.played ? r2((out.sg[k] * 18) / out.played) : 0 }
  return out
}

export interface Agg { rounds: number; per18: Record<Key, number>; score18: number; bands: Partial<Record<Band, { n: number; per18: number; perShot: number }>>; fir: number | null; gir: number | null; scr: number | null; threePutt: number | null; putts18: number; pens18: number }
const pct = (a: number, b: number) => (b ? Math.round((a / b) * 100) : null)
export function aggregate(cs: RoundCalc[]): Agg {
  const n = cs.reduce((a, c) => a + c.played, 0)
  const k = n ? 18 / n : 0
  const s = (f: (c: RoundCalc) => number) => cs.reduce((a, c) => a + f(c), 0)
  const bands: Agg['bands'] = {}
  for (const b of BANDS) {
    const m = s((c) => c.bands[b]?.n ?? 0)
    if (m) { const sg = s((c) => c.bands[b]?.sg ?? 0); bands[b] = { n: m, per18: r2(sg * k), perShot: r2(sg / m) } }
  }
  return {
    rounds: cs.length, score18: r2(s((c) => c.strokes) * k), bands,
    per18: Object.fromEntries(KEYS.map((x) => [x, r2(s((c) => c.sg[x]) * k)])) as Record<Key, number>,
    fir: pct(s((c) => c.stats.firHit), s((c) => c.stats.firAtt)), gir: pct(s((c) => c.stats.gir), n), scr: pct(s((c) => c.stats.scr), s((c) => c.stats.scrAtt)),
    threePutt: pct(s((c) => c.stats.threePutt), s((c) => c.stats.puttHoles)), putts18: r2(s((c) => c.putts) * k), pens18: r2(s((c) => c.pens) * k),
  }
}

export type Ref = Record<Area | 'total', number>
/**
 * Mốc theo handicap: SG mỗi 18 hố so với Tour. TẠM DÙNG: gốc Broadie 2008 (golfer nghiệp dư 9–70 tuổi),
 * phần quy về handicap là ước lượng, chưa kiểm chứng với golfer trẻ Việt Nam.
 */
export const TARGETS: { hcp: number; long: number; short: number; putt: number }[] = [
  { hcp: 0, long: -3.7, short: -1.05, putt: -0.65 }, { hcp: 5, long: -5.9, short: -2.05, putt: -1.45 }, { hcp: 10, long: -8.9, short: -3.35, putt: -2.05 },
  { hcp: 15, long: -11.8, short: -4.55, putt: -2.65 }, { hcp: 20, long: -14.9, short: -6.05, putt: -3.55 }, { hcp: 25, long: -18, short: -7.75, putt: -4.65 },
  { hcp: 30, long: -21.2, short: -9.45, putt: -5.75 },
]
export const AREAS: Area[] = ['long', 'short', 'putt']
export function target(hcp: number): Ref {
  const v = (a: Area) => r2(interp(TARGETS.map((t) => [t.hcp, t[a]]), Math.max(0, hcp)))
  const o = { long: v('long'), short: v('short'), putt: v('putt') }
  return { ...o, total: r2(o.long + o.short + o.putt) }
}
// Bảng level – handicap anh Long chốt 12/11/2026 (L10–20)
const LEVEL_HCP: Record<number, number> = { 10: 38, 11: 30, 12: 25, 13: 20, 14: 18, 15: 16, 16: 15, 17: 12, 18: 10, 19: 8, 20: 5 }
/** Mốc mặc định = handicap của level kế tiếp. */
export const defaultTarget = (level: number | null) => (level == null ? 20 : LEVEL_HCP[Math.min(20, Math.max(10, level + 1))])

export interface Focus { band: Band; n: number; perShot: number }
/** Mảng tốt nhất và tối đa 3 việc nên tập: mảng dưới mốc nhiều nhất trước, mỗi mảng lấy nhóm cú mất nhiều gậy nhất. */
export function insights(agg: Agg, ref: Ref) {
  const cats = AREAS.map((area) => ({ area, gap: r2(agg.per18[area] - ref[area]) }))
  const sorted = [...cats].sort((a, b) => a.gap - b.gap)
  const inArea = (a: Area) => BANDS.filter((b) => BAND_AREA[b] === a && (agg.bands[b]?.n ?? 0) >= 3).sort((x, y) => agg.bands[x]!.per18 - agg.bands[y]!.per18)
  const below = sorted.filter((c) => c.gap < 0)
  const picks = [...below.flatMap((c) => inArea(c.area).slice(0, 1)), ...(below[0] ? inArea(below[0].area).slice(1) : [])]
  return { cats, best: sorted[2], focus: picks.slice(0, 3).map((b): Focus => ({ band: b, n: agg.bands[b]!.n, perShot: agg.bands[b]!.perShot })) }
}
