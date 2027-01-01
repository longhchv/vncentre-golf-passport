import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { CircleCheck } from 'lucide-react'
import { Card } from '@/components/ui/card'
import { clubName, pct, type RangeRow } from '@/features/game/rangeHistory'
import { vnToday } from '@/features/training/planner'
import { useLang } from '@/lib/i18nField'
import { cn } from '@/lib/utils'
import type { Focus, Hole } from './engine'
import { useNum } from './parts'
import { rangePlan } from './plan'
import { clubLines } from './range'

/** Bài tập hôm nay cho Driving Range của VN Centre Golf Simulator; kết quả tự tích khi app gửi buổi tập lên. */
export function RangePlanCard({ studentId, rows, focus }: { studentId: string; rows: RangeRow[]; focus: Focus[] }) {
  const { t } = useTranslation()
  const en = useLang() === 'en'
  const { long, uLong } = useNum()
  const plan = rangePlan(rows, focus, vnToday())
  const done = plan.items.filter((x) => x.n >= x.balls).length
  return (
    <Card className="space-y-3 p-4">
      <div><h2 className="font-bold">{t('sg.range.title')}</h2><p className="text-sm text-navy/70">{t(`sg.range.${plan.mode}`, { b: plan.bands.map((b) => t(`sg.band.${b}`)).join('; ') })}</p></div>
      <ul className="divide-y divide-navy/10">
        {plan.items.map((x) => (
          <li key={`${x.club}-${x.tg}`} className="flex items-center gap-3 py-2.5">
            <CircleCheck aria-hidden className={cn('h-6 w-6 shrink-0', x.n >= x.balls ? 'text-emerald-600' : 'text-navy/20')} />
            <span className="min-w-0 flex-1"><b className="block">{x.club ? clubName(x.club, en) : t('sg.range.anyWedge')}</b><span className="text-sm text-navy/70">{x.tg ? t('sg.range.target', { d: `${long(x.tg)} ${uLong}` }) : t('sg.range.noTarget')}</span></span>
            <span className="text-right tabular-nums"><b>{x.n}/{x.balls}</b><span className="block text-sm text-navy/70">{x.tg && x.n ? t('sg.range.in', { p: pct(x.hits, x.n) }) : t('sg.range.balls')}</span></span>
          </li>
        ))}
      </ul>
      {done === plan.items.length && <p className="font-semibold text-emerald-700">{t('sg.range.done')}</p>}
      <p className="text-sm text-navy/70">{t('sg.range.how')}</p>
      <div className="flex flex-wrap gap-x-5">
        {rows.length > 0 && <Link to={`/noi-game/buoi-tap/${studentId}`} className="inline-flex min-h-11 items-center font-semibold text-bronze">{t('sg.range.history')}</Link>}
        <Link to="/noi-game" className="inline-flex min-h-11 items-center font-semibold text-bronze">{t('sg.range.link')}</Link>
      </div>
    </Card>
  )
}

/** Cự ly từng gậy: carry ở sân tập cạnh cự ly đo GPS trên sân. */
export function ClubTable({ holes, rows }: { holes: Hole[]; rows: RangeRow[] }) {
  const { t } = useTranslation()
  const { long, uLong } = useNum()
  const list = clubLines(holes, rows, vnToday())
  if (!list.length) return null
  const cell = (y: number | null, n: number) => (y == null ? <span className="text-navy/40">–</span> : <><b>{long(y)} {uLong}</b><span className="block text-navy/60">{t('sg.range.nShots', { n })}</span></>)
  return (
    <Card className="space-y-2 p-4">
      <h2 className="font-bold">{t('sg.clubs')}</h2>
      <table className="w-full text-sm tabular-nums">
        <thead><tr className="text-navy/60"><th className="text-left font-semibold">{t('sg.club')}</th><th className="text-right font-semibold">{t('sg.range.colRange')}</th><th className="text-right font-semibold">{t('sg.range.colCourse')}</th><th className="text-right font-semibold">{t('sg.clubMax')}</th></tr></thead>
        <tbody className="divide-y divide-navy/10">{list.map((c) => <tr key={c.club}><td className="py-2 font-semibold">{c.club}</td><td className="text-right">{cell(c.range, c.rangeN)}</td><td className="text-right">{cell(c.course, c.courseN)}</td><td className="text-right">{c.max == null ? <span className="text-navy/40">–</span> : long(c.max)}</td></tr>)}</tbody>
      </table>
      <p className="text-sm text-navy/60">{t('sg.range.clubsHint')}</p>
    </Card>
  )
}
