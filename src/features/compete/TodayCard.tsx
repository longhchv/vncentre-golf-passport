import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { Check, ListChecks } from 'lucide-react'
import { Card } from '@/components/ui/card'
import { useLocalized } from '@/lib/i18nField'
import { boostDay } from '@/features/training/boost'
import { useBoostData } from '@/features/training/boostData'
import { useDistances } from '@/features/training/units'

/** Việc tập hôm nay theo kế hoạch chuẩn bị giải, ở màn hình đầu. Đánh dấu đã làm trong trang kế hoạch. */
export function TodayCard({ studentId, to }: { studentId: string; to: string }) {
  const { t } = useTranslation()
  const loc = useLocalized()
  const dist = useDistances()
  const d = useBoostData(studentId).data
  const plan = d?.plan
  const pkg = plan && d.pkgs.find((p) => p.code === plan.package_code)
  if (!d || !plan || !pkg) return null
  const eff = d.overload ? { ...plan, minutes_per_day: Math.max(10, Math.round(plan.minutes_per_day / 10) * 5) } : plan
  const day = boostDay(d.today, eff, pkg, d.split, d.drills, d.level)
  const area = (code: string) => {
    if (['test', 'game', 'warmup'].includes(code)) return t(`training.boost.area.${code}`)
    const s = d.split.find((x) => x.code === code)
    return s ? loc(s, 'name') : code
  }
  return (
    <Card className="space-y-2 p-4">
      <p className="flex items-center gap-2 font-bold"><ListChecks className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.todayTitle')}{day.kind === 'train' ? ` · ${day.minutes} ${t('training.keep.min')}` : ''}</p>
      {day.kind === 'train' ? (
        <ul className="space-y-1 text-sm">
          {day.items.map((it) => (
            <li key={it.key} className="flex gap-2">
              <Check className={`mt-0.5 h-4 w-4 shrink-0 ${d.done.has(`${day.date}|${it.key}`) ? 'text-emerald-600' : 'text-navy/20'}`} aria-hidden />
              <span><span className="font-semibold">{area(it.area)}</span> · {it.minutes} {t('training.keep.min')}{it.drill ? <span className="text-navy/60"> · {dist.text(loc(it.drill, 'title'), true)}</span> : null}</span>
            </li>
          ))}
        </ul>
      ) : <p className="text-sm text-navy/70">{t(`training.boost.kind.${day.kind}`)}</p>}
      <Link to={to} className="inline-flex min-h-9 items-center text-sm font-semibold text-bronze">{t('compete.openPlan')}</Link>
    </Card>
  )
}
