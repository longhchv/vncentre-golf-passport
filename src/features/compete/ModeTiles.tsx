import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { ChartNoAxesColumn, ChevronRight, Dumbbell, GraduationCap, Ruler, Trophy } from 'lucide-react'
import { useTrainingEnabled } from '@/features/training/api'
import { daysBetween } from '@/features/training/boost'
import { vnToday } from '@/features/training/planner'
import { useLocalized } from '@/lib/i18nField'
import { summarize } from '@/features/profile/externalResults'
import { useScholarshipRoadmap } from '@/features/profile/ScholarshipChecklist'
import { useSgHome } from '@/features/sg/api'
import { RankStrip } from './Rankings'
import { TodayCard } from './TodayCard'
import { useExternalResults, useNextEvent, useSchedule, useTrainingBrief } from './api'

/** Hai ô "Thi đấu" và "Tập luyện" ở màn hình đầu sau khi đăng nhập (anh Long, 24/12/2026). */
export function ModeTiles({ studentId, competeTo, trainingTo, scholarshipTo, adult = false }: { studentId: string; competeTo: string; trainingTo: string; scholarshipTo: string; adult?: boolean }) {
  const { t } = useTranslation()
  const loc = useLocalized()
  const enabled = useTrainingEnabled()
  const next = useNextEvent(studentId)
  const results = useExternalResults(studentId)
  const brief = useTrainingBrief(studentId, Boolean(enabled.data) && !adult)
  const roadmap = useScholarshipRoadmap(studentId, !adult)
  const tracks = roadmap.data?.tracks ?? []
  const todo = roadmap.data?.items.filter((i) => i.bucket === 'now').length ?? 0
  const sum = summarize(results.data ?? [])
  const planned = useSchedule(studentId).data ?? []
  const first = planned.at(0)
  const left = next.data ? daysBetween(vnToday(), next.data.event_date) : null
  // Phân tích thành tích: null khi chưa bật cho hồ sơ này
  const sg = useSgHome(studentId).data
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
            : first ? t('compete.tileNext', { name: first.event_name, n: daysBetween(vnToday(), first.event_date) })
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
    {sg && (
      <Link to={competeTo.replace('/compete', '/analysis')} className="flex items-center gap-3 rounded-2xl border border-navy/10 bg-white p-4 shadow-sm">
        <ChartNoAxesColumn className="h-6 w-6 shrink-0 text-bronze" aria-hidden />
        <span className="min-w-0 flex-1">
          <span className="block text-lg font-bold">{t('sg.title')}</span>
          <span className="block text-sm text-navy/70">{sg.rounds.length ? t('sg.tileRounds', { n: sg.rounds.length }) : t('sg.tile')}</span>
        </span>
        <ChevronRight className="h-5 w-5 shrink-0 text-navy/40" aria-hidden />
      </Link>
    )}
    {enabled.data && next.data && !adult && <TodayCard studentId={studentId} to={`${trainingTo}/boost`} />}
    {!adult && (
      <Link to={scholarshipTo.replace('/scholarship', '/peers')} className="flex min-h-11 items-center gap-3 rounded-2xl border border-navy/10 bg-white p-4 shadow-sm">
        <Ruler className="h-6 w-6 shrink-0 text-bronze" aria-hidden />
        <span className="min-w-0 flex-1">
          <span className="block text-lg font-bold">{t('peers.title')}</span>
          <span className="block text-sm text-navy/70">{t('peers.entry')}</span>
        </span>
        <ChevronRight className="h-5 w-5 shrink-0 text-navy/40" aria-hidden />
      </Link>
    )}
    {roadmap.data && (
      <Link to={scholarshipTo} className="flex items-center gap-3 rounded-2xl border border-navy/10 bg-white p-4 shadow-sm">
        <GraduationCap className="h-6 w-6 shrink-0 text-bronze" aria-hidden />
        <span className="min-w-0 flex-1">
          <span className="block text-lg font-bold">{t('compete.scholarship')}</span>
          <span className="block text-sm text-navy/70">
            {tracks.length
              ? [tracks.map((x) => t(`scholarship.track.${x}.name`)).join(', '), todo ? t('compete.scholarshipTodo', { n: todo }) : null].filter(Boolean).join(' · ')
              : t('compete.scholarshipPick')}
          </span>
        </span>
        <ChevronRight className="h-5 w-5 shrink-0 text-navy/40" aria-hidden />
      </Link>
    )}
    </div>
  )
}
