import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useLang } from '@/lib/i18nField'
import { cn } from '@/lib/utils'
import { Input } from '@/components/ui/form'
import { useUnit } from '@/features/training/units'
import { calcHole, holeDone, type Area, type Hole, type HoleCalc, type Pos } from './engine'

export const tone = (n: number) => (Math.round(n * 10) > 0 ? 'text-emerald-700' : Math.round(n * 10) < 0 ? 'text-red-700' : 'text-navy/60')
const svgTone = (n: number) => (n > 0.004 ? 'fill-emerald-700' : n < -0.004 ? 'fill-red-700' : 'fill-navy/60')

/** Số theo ngôn ngữ (dấu phẩy thập phân tiếng Việt) và khoảng cách theo đơn vị đang chọn. */
export function useNum() {
  const vi = useLang() === 'vi'
  const metre = useUnit() === 'metre'
  const num = (n: number, d = 1) => { const s = n.toFixed(d).replace('-', '−').replace(/^−(0([.]0+)?)$/, '$1'); return vi ? s.replace('.', ',') : s }
  return {
    num, metre,
    sgn: (n: number) => (Math.round(n * 10) > 0 ? '+' : '') + num(n),
    long: (yd: number) => String(metre ? Math.round(yd * 0.9144) : yd),
    short: (ft: number) => (metre ? num(ft * 0.3048).replace(/[.,]0$/, '') : num(ft).replace(/[.,]0$/, '')),
    uLong: metre ? 'm' : 'yd',
    uShort: metre ? 'm' : 'ft',
  }
}

/** Ô khoảng cách: kho luôn giữ yard / feet, màn hình theo đơn vị đang chọn. Đổi hố hoặc đơn vị thì truyền key mới. */
export function DistInput({ value, putt = false, onChange, label, autoFocus }: { value: number | null; putt?: boolean; onChange: (v: number | null) => void; label: string; autoFocus?: boolean }) {
  const { metre, uLong, uShort } = useNum()
  const k = putt ? 0.3048 : 0.9144
  const [text, setText] = useState(value == null ? '' : String(metre ? (putt ? Math.round(value * k * 10) / 10 : Math.round(value * k)) : value))
  return (
    <span className="flex shrink-0 items-center gap-1.5">
      <Input className="w-20 px-2 text-right tabular-nums" inputMode="decimal" autoFocus={autoFocus} value={text} aria-label={label}
        onChange={(e) => {
          setText(e.target.value)
          const n = Number(e.target.value.replace(',', '.'))
          const max = putt ? 300 : 800
          const v = metre ? n / k : n
          onChange(n > 0 && v <= max ? (putt ? Math.round(v * 10) / 10 : Math.max(1, Math.round(v))) : null)
        }} />
      <span className="w-5 text-sm text-navy/60">{putt ? uShort : uLong}</span>
    </span>
  )
}

/** Ba mảng so với mốc: vạch giữa là mốc. */
export function GapBars({ cats }: { cats: { area: Area; gap: number }[] }) {
  const { t } = useTranslation()
  const { sgn } = useNum()
  const max = Math.ceil(Math.max(1, ...cats.map((c) => Math.abs(c.gap))))
  return (
    <div className="space-y-3">
      {cats.map((c) => (
        <div key={c.area}>
          <div className="flex justify-between gap-3"><span>{t(`sg.area.${c.area}`)}</span><b className={cn('tabular-nums', tone(c.gap))}>{sgn(c.gap)}</b></div>
          <div className="relative mt-1 h-3 overflow-hidden rounded-full bg-navy/8">
            <div className={cn('absolute inset-y-0', c.gap >= 0 ? 'left-1/2 rounded-r-full bg-emerald-600' : 'right-1/2 rounded-l-full bg-red-600')} style={{ width: `${(Math.abs(c.gap) / max) * 50}%` }} />
            <div className="absolute inset-y-0 left-1/2 w-0.5 bg-navy" />
          </div>
        </div>
      ))}
    </div>
  )
}

export function Ring({ value, label }: { value: number | null; label: string }) {
  const C = 2 * Math.PI * 24
  return (
    <div className="flex flex-col items-center gap-1 text-center">
      <svg viewBox="0 0 64 64" className="h-20 w-20" role="img" aria-label={`${label}: ${value ?? '–'}%`}>
        <circle cx="32" cy="32" r="24" fill="none" strokeWidth="6" className="stroke-navy/10" />
        {value ? <circle cx="32" cy="32" r="24" fill="none" strokeWidth="6" strokeLinecap="round" className="stroke-bronze" strokeDasharray={`${(value / 100) * C} ${C}`} transform="rotate(-90 32 32)" /> : null}
        <text x="32" y="36.5" textAnchor="middle" className="fill-navy text-[13px] font-bold">{value == null ? '–' : `${value}%`}</text>
      </svg>
      <span className="text-sm text-navy/65">{label}</span>
    </div>
  )
}

export function Trend({ points, goal }: { points: { label: string; v: number }[]; goal: number }) {
  const { t } = useTranslation()
  const { num } = useNum()
  const [W, H, L, R, T, B] = [320, 150, 34, 34, 18, 26]
  const all = [...points.map((p) => p.v), goal]
  const lo = Math.floor(Math.min(...all) - 1)
  const hi = Math.ceil(Math.max(...all) + 1)
  const x = (i: number) => (points.length === 1 ? W / 2 : L + (i * (W - L - R)) / (points.length - 1))
  const y = (v: number) => T + ((hi - v) * (H - T - B)) / (hi - lo)
  const last = points.length - 1
  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="w-full" role="img" aria-label={t('sg.trend')}>
      {[hi, lo].map((g) => (
        <g key={g}><line x1={L} x2={W - R} y1={y(g)} y2={y(g)} className="stroke-navy/15" /><text x={L - 6} y={y(g) + 3.5} textAnchor="end" className="fill-navy/60 text-[10px]">{num(g, 0)}</text></g>
      ))}
      <line x1={L} x2={W - R} y1={y(goal)} y2={y(goal)} strokeDasharray="4 4" className="stroke-bronze" />
      <text x={W - R + 4} y={y(goal) + 3.5} className="fill-bronze text-[10px]">{t('sg.goalLine')}</text>
      <polyline points={points.map((p, i) => `${x(i)},${y(p.v)}`).join(' ')} fill="none" strokeWidth="2" strokeLinejoin="round" className="stroke-navy" />
      {points.map((p, i) => <circle key={i} cx={x(i)} cy={y(p.v)} r={i === last ? 5.5 : 3.5} strokeWidth="2" className={cn('stroke-white', i === last ? 'fill-gold' : 'fill-navy')} />)}
      <text x={x(last)} y={y(points[last].v) - 10} textAnchor="middle" className="fill-navy text-[11px] font-bold">{num(points[last].v)}</text>
      <text x={L} y={H - 8} className="fill-navy/60 text-[10px]">{points[0].label}</text>
      {last > 0 && <text x={W - R} y={H - 8} textAnchor="end" className="fill-navy/60 text-[10px]">{points[last].label}</text>}
    </svg>
  )
}

/** Sơ đồ đường bóng một hố: tee bên trái, green bên phải, mỗi cung là một cú kèm số gậy được / mất. */
export function HoleStrip({ hole: h }: { hole: Hole }) {
  const { t } = useTranslation()
  const { sgn, long, short, uShort } = useNum()
  if (!h.len) return <p className="text-sm text-navy/60">{t('sg.stripEmpty')}</p>
  const len = h.len
  const [W, L, G, Y] = [328, 18, 292, 80]
  const calc = holeDone(h) ? calcHole(h) : null
  const x = (d: number) => L + Math.max(0, Math.min(1, (len - d) / len)) * (G - 26 - L)
  const starts = [{ lie: 'T', d: len } as Pos, ...h.pos.filter((p) => Number(p.d) > 0)]
  const putt = calc?.shots.find((s) => s.cat === 'putt')
  return (
    <svg viewBox={`0 0 ${W} 126`} className="w-full" role="img" aria-label={t('sg.stripLabel', { n: starts.length })}>
      <line x1={L} x2={G - 22} y1={Y} y2={Y} strokeWidth="2" className="stroke-navy/15" />
      <ellipse cx={G} cy={Y} rx="24" ry="10" className="fill-emerald-100 stroke-emerald-700" />
      <path d={`M${G + 6} ${Y}v-30l12 4.5-12 4.5`} className="fill-gold stroke-navy" strokeWidth="1.4" strokeLinejoin="round" />
      {starts.map((p, i) => {
        const a = x(Number(p.d))
        const nx = starts[i + 1]
        const b = nx ? x(Number(nx.d)) : h.onGreen ? G - 10 : h.onGreen === false ? G + 6 : null
        const sg = calc?.shots[i]?.sg
        const loop = b != null && Math.abs(b - a) < 6
        const high = b == null ? 0 : loop ? 52 : Math.min(50, 14 + Math.abs(b - a) * 0.26)
        const label = sg == null ? null : sgn(sg) + (nx?.pen ? ` (${t('sg.penShort', { n: nx.pen })})` : '')
        return (
          <g key={i}>
            {b != null && <path d={loop ? `M${a} ${Y}c-16 -34 16 -34 0 0` : `M${a} ${Y}Q${(a + b) / 2} ${Y - high} ${b} ${Y}`} fill="none" strokeWidth="1.6" className="stroke-navy" />}
            {label && b != null && sg != null && <text x={loop ? Math.max(4, a - 8) : Math.max(18, Math.min(W - 52, (a + b) / 2))} y={loop ? Y - 36 - (i % 2) * 12 : Y - high / 2 - 6} textAnchor={loop ? 'start' : 'middle'} className={cn('text-[10.5px] font-bold', svgTone(sg))}>{label}</text>}
            <circle cx={a} cy={Y} r="4.5" strokeWidth="1.8" className={cn('stroke-navy', p.lie === 'F' || p.lie === 'T' ? 'fill-navy' : 'fill-white')} />
            {!(i > 0 && p.lie === 'T') && <text x={i ? a : 4} y={Y + 16 + (i % 2) * 12} textAnchor={i ? 'middle' : 'start'} className="fill-navy/65 text-[9.5px]">{t(`sg.lieShort.${p.lie}`)} {long(Number(p.d))}</text>}
          </g>
        )
      })}
      {h.onGreen && h.fp != null && h.fp > 0 && (
        <>
          <circle cx={G - 10} cy={Y} r="3.5" strokeWidth="1.5" className="fill-white stroke-navy" />
          <text x={W - 4} y={Y + 40} textAnchor="end" className="fill-navy/65 text-[9.5px]">{t('sg.puttsFrom', { n: h.putts, d: `${short(h.fp)} ${uShort}` })}</text>
          {putt && <text x={W - 4} y={Y - 42} textAnchor="end" className={cn('text-[10.5px] font-bold', svgTone(putt.sg))}>putt {sgn(putt.sg)}</text>}
        </>
      )}
    </svg>
  )
}

function mark(d: number) {
  if (d <= -2) return 'rounded-full border-2 border-emerald-700 text-emerald-700 ring-2 ring-emerald-700 ring-offset-1'
  if (d === -1) return 'rounded-full border-2 border-emerald-700 text-emerald-700'
  if (d === 0) return 'border-transparent'
  if (d === 1) return 'border-2 border-red-700 text-red-700'
  if (d === 2) return 'border-2 border-red-700 text-red-700 ring-2 ring-red-700 ring-offset-1'
  return 'bg-red-700 text-white'
}
/** Thẻ điểm: birdie khoanh tròn, bogey ô vuông, double ô vuông kép, từ triple tô đậm. */
export function Scorecard({ holes, calcs, sel, onSelect }: { holes: Hole[]; calcs: (HoleCalc | null)[]; sel: number; onSelect: (i: number) => void }) {
  const { t } = useTranslation()
  return (
    <div className="space-y-3">
      {[0, 9].filter((f) => f < holes.length).map((from) => {
        const part = holes.slice(from, from + 9)
        const cs = calcs.slice(from, from + 9)
        return (
          <table key={from} className="w-full table-fixed text-center text-sm tabular-nums">
            <tbody>
              <tr className="text-navy/60"><th className="w-9 text-left text-xs font-semibold">{t('sg.hole')}</th>{part.map((_, i) => <td key={i} className={cn('py-1', sel === from + i && 'bg-gold/25')}>{from + i + 1}</td>)}<td className="w-8 font-semibold">{from ? 'In' : 'Out'}</td></tr>
              <tr className="border-y border-navy/10"><th className="text-left text-xs font-semibold text-navy/60">Par</th>{part.map((h, i) => <td key={i} className={cn('py-1', sel === from + i && 'bg-gold/25')}>{h.par}</td>)}<td className="font-semibold">{part.reduce((a, h, i) => a + (cs[i] ? h.par : 0), 0)}</td></tr>
              <tr><th className="text-left text-xs font-semibold text-navy/60">{t('sg.strokes')}</th>{part.map((_, i) => { const c = cs[i]; return (
                <td key={i} className={cn('py-1.5', sel === from + i && 'bg-gold/25')}>{c ? <button type="button" onClick={() => onSelect(from + i)} aria-label={t('sg.holeN', { n: from + i + 1 })} className={cn('inline-grid h-6 w-6 place-items-center font-semibold', mark(c.toPar))}>{c.strokes}</button> : '–'}</td>
              ) })}<td className="font-bold">{cs.reduce((a, c) => a + (c?.strokes ?? 0), 0)}</td></tr>
            </tbody>
          </table>
        )
      })}
    </div>
  )
}
