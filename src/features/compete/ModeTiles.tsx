import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { ChevronRight, Dumbbell, Trophy } from 'lucide-react'
import { useTrainingEnabled } from '@/features/training/api'
import { daysBetween } from '@/features/training/boost'
import { vnToday } from '@/features/training/planner'
import { useLocalized } from '@/lib/i18nField'
import { summarize } from '@/features/profile/externalResults'
import { RankStrip } from './Rankings'
import { useExternalResults, useNextEvent, useTrainingBrief } from './api'

/** Hai ô "Thi đấu" và "Tập luyện" ở màn hình đầu sau khi đăng nhập (anh Long, 24/12/2026). */
export function ModeTiles({ studentId, competeTo, trainingTo, adult = false }: { studentId: string; competeTo: string; trainingTo: string; adult?: boolean }) {
  const { t } = useTranslation()
  const loc = useLocalized()
  const enabled = useTrainingEnabled()
  const next = useNextEvent(studentId)
  const results = useExternalResults(studentId)
  const brief = useTrainingBrief(studentId, Boolean(enabled.data) && !adult)
  const sum = summarize(results.data ?? [])
  const left = next.data ? daysBetween(vnToday(), next.data.event_date) : null
  const tile = 'flex min-h-32 flex-col rounded-2xl p-4 text-left shadow-sm'
  return (
    <div className="space-y-3">
    <RankStrip studentId={studentId} />
    <div className="grid grid-cols-2 gap-3">
      <Link to={competeTo} className={`${tile} bg-navy text-white`}>
        <span className="flex items-center justify-between"><Trophy className="h-6 w-6 text-gold" aria-hidden /><ChevronRight className="h-5 w-5 text-white/50" aria-hidden /></span>
        <span className="pt-2 text-lg font-bold">{t('compete.title')}</span>
        <span className="text-sm text-white/75">
          {next.data ? t('compete.tileNext', { name: next.data.event_name, n: left })
            : sum.total ? t('compete.tileResults', { total: sum.total, top3: sum.top3 }) : t('compete.tileEmpty')}
        </span>
      </Link>
      {enabled.data && (
        <Link to={trainingTo} className={`${tile} border border-gold bg-gold/20`}>
          <span className="flex items-center justify-between"><Dumbbell className="h-6 w-6 text-bronze" aria-hidden /><ChevronRight className="h-5 w-5 text-navy/40" aria-hidden /></span>
          <span className="pt-2 text-lg font-bold">{t('training.title')}</span>
          <span className="text-sm text-navy/70">
            {brief.data?.next ? t('compete.tileCard', { level: brief.data.level, name: loc(brief.data.next, 'title') })
              : brief.data?.total ? t('compete.tileCards', { level: brief.data.level, done: brief.data.done, total: brief.data.total })
                : t('compete.tileTraining')}
          </span>
        </Link>
      )}
    </div>
    </div>
  )
}
