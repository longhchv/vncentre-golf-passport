import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { useTranslation } from 'react-i18next'
import { CalendarCheck, CalendarDays, ChevronLeft, ExternalLink, Flag, MapPin, Target } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Badge, Card } from '@/components/ui/card'
import { useToast } from '@/components/ui/toast'
import { errorMessage } from '@/lib/db'
import { cn } from '@/lib/utils'
import { formatDate } from '@/lib/i18nField'
import { useTrainingEnabled } from '@/features/training/api'
import { daysBetween } from '@/features/training/boost'
import { vnToday } from '@/features/training/planner'
import { ExternalResults } from '@/features/profile/ExternalResults'
import { LeagueAchievements } from '@/features/league/LeagueAchievements'
import { RankStrip } from './Rankings'
import { DIVISIONS, divisionFor, splitByFit, type Division, type UpcomingEvent } from './events'
import { useCompeteStudent, useNextEvent, useSchedule, useScheduleActions, useUpcomingEvents } from './api'
import { Schedule } from './Schedule'

/** Thi đấu (anh Long, 24/12/2026): 1 Giải sắp tới · 2 Chuẩn bị (Tăng tốc trước giải) · 3 Kết quả từng vòng. */
export function ParentCompetePage() {
  const { studentId = '' } = useParams()
  return <Compete studentId={studentId} home="/app" boost={`/app/training/kid/${studentId}/boost`} />
}
export function StudentCompetePage() {
  const { studentId } = useAuth()
  const { t } = useTranslation()
  if (!studentId) return <p className="text-navy/60">{t('errors.loadFailed')}</p>
  return <Compete studentId={studentId} home="/me" boost="/me/training/boost" />
}

function Compete({ studentId, home, boost }: { studentId: string; home: string; boost: string }) {
  const { t, i18n } = useTranslation()
  const student = useCompeteStudent(studentId)
  const next = useNextEvent(studentId)
  const enabled = useTrainingEnabled()
  const today = vnToday()
  return (
    <div className="mx-auto max-w-2xl space-y-6">
      <Link to={home} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze"><ChevronLeft className="h-4 w-4" /> {t('parent.nav.home')}</Link>
      <div>
        <h1 className="text-2xl font-bold">{t('compete.title')}</h1>
        {student.data && <p className="text-sm text-navy/60">{student.data.name}</p>}
      </div>

      <RankStrip studentId={studentId} />

      <section className="space-y-3">
        <h2 className="flex items-center gap-2 text-lg font-bold"><CalendarCheck className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.schedule')}</h2>
        <Schedule studentId={studentId} boost={enabled.data ? boost : null} preparing={next.data?.event_name ?? null} />
      </section>

      <section className="space-y-3">
        <h2 className="flex items-center gap-2 text-lg font-bold"><CalendarDays className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.upcoming')}</h2>
        {!student.isPending && <Upcoming studentId={studentId} birthYear={student.data?.birthYear ?? null} boost={enabled.data ? boost : null} preparing={next.data?.event_name ?? null} />}
      </section>

      {enabled.data && (
        <section className="space-y-3">
          <h2 className="flex items-center gap-2 text-lg font-bold"><Target className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.prepare')}</h2>
          <Card className="space-y-3 p-4">
            {next.data ? (
              <>
                <div>
                  <p className="font-semibold">{next.data.event_name}</p>
                  <p className="text-sm text-navy/65">
                    {[formatDate(next.data.event_date, i18n.language), next.data.course_name, t('compete.daysLeft', { n: daysBetween(today, next.data.event_date) })].filter(Boolean).join(' · ')}
                  </p>
                </div>
                <Button asChild size="full"><Link to={boost}>{t('compete.openPlan')}</Link></Button>
              </>
            ) : (
              <>
                <p className="text-navy/70">{t('compete.noPlan')}</p>
                <Button asChild variant="outline" size="full"><Link to={boost}>{t('compete.makePlan')}</Link></Button>
              </>
            )}
          </Card>
        </section>
      )}

      <section className="space-y-3">
        <h2 className="flex items-center gap-2 text-lg font-bold"><Flag className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.results')}</h2>
        <ExternalResults studentId={studentId} />
        <LeagueAchievements studentId={studentId} className="w-full" />
        <p className="text-sm text-navy/55">{t('compete.resultsHint')}</p>
      </section>
    </div>
  )
}

const FIRST = 4

export function Upcoming({ studentId, birthYear, boost, preparing }: { studentId: string; birthYear: number | null; boost: string | null; preparing: string | null }) {
  const { t } = useTranslation()
  const q = useUpcomingEvents()
  const planned = useSchedule(studentId).data ?? []
  const year = Number(vnToday().slice(0, 4))
  // Tháng 12: gần như mọi giải sắp tới đều ở năm sau nên lấy bảng tuổi của năm sau
  const mine = divisionFor(birthYear, vnToday().slice(5, 7) === '12' ? year + 1 : year)
  const [picked, setPicked] = useState<Division | 'all' | null>(null)
  const [all, setAll] = useState(false)
  if (q.isPending) return <p className="text-navy/60">{t('common.loading')}</p>
  if (q.isError) return <p className="text-red-700">{t('errors.loadFailed')}</p>
  const sel = picked ?? mine ?? 'all'
  const { fit, unknown } = splitByFit(q.data, sel === 'all' ? null : sel)
  const total = fit.length + unknown.length
  const shownFit = all ? fit : fit.slice(0, FIRST)
  const shownUnknown = all ? unknown : unknown.slice(0, Math.max(0, FIRST - fit.length))
  const chip = (v: Division | 'all', label: string) => (
    <button key={String(v)} type="button" aria-pressed={sel === v} onClick={() => { setPicked(v); setAll(false) }}
      className={cn('min-h-10 rounded-full border-2 px-3 text-sm font-semibold', sel === v ? 'border-bronze bg-gold/25' : 'border-navy/15 bg-white text-navy/70')}>
      {label}
    </button>
  )
  const row = (e: UpcomingEvent) => <EventRow key={`${e.name}|${e.date}`} e={e} studentId={studentId} planned={planned.some((p) => p.event_name === e.name.trim().slice(0, 160) && p.event_date === e.date)} boost={boost} preparing={preparing === e.name} />
  return (
    <div className="space-y-3">
      <div className="flex flex-wrap gap-2" role="group" aria-label={t('compete.ageGroup')}>
        {DIVISIONS.map((d) => chip(d, d === mine ? t('compete.mine', { n: d }) : `U${d}`))}
        {chip('all', t('compete.all'))}
      </div>
      {total === 0 && <p className="text-navy/60">{t('compete.none')}</p>}
      {shownFit.length > 0 && <Card className="divide-y divide-navy/10 px-4">{shownFit.map(row)}</Card>}
      {shownUnknown.length > 0 && (
        <>
          <p className="text-sm font-semibold text-navy/65">{t('compete.unknownAge')}</p>
          <Card className="divide-y divide-navy/10 px-4">{shownUnknown.map(row)}</Card>
        </>
      )}
      {total > FIRST && (
        <Button variant="outline" size="full" onClick={() => setAll(!all)}>{all ? t('compete.less') : t('compete.more', { n: total })}</Button>
      )}
      <p className="text-xs text-navy/55">{t('compete.source')}</p>
    </div>
  )
}

function EventRow({ e, studentId, planned, boost, preparing }: { e: UpcomingEvent; studentId: string; planned: boolean; boost: string | null; preparing: boolean }) {
  const { t } = useTranslation()
  const toast = useToast()
  const { set } = useScheduleActions(studentId)
  const left = e.date ? daysBetween(vnToday(), e.date) : null
  return (
    <div className="space-y-1 py-3">
      <div className="flex items-start justify-between gap-3">
        <p className="font-semibold">{e.name}</p>
        {left != null && <Badge tone={left <= 14 ? 'warn' : undefined} className="shrink-0">{left === 0 ? t('compete.today') : t('compete.daysLeft', { n: left })}</Badge>}
      </div>
      <p className="text-sm text-navy/70">{[e.when_text ?? t('compete.noDate'), e.age_text].filter(Boolean).join(' · ')}</p>
      {e.place && <p className="flex items-start gap-1 text-sm text-navy/70"><MapPin className="mt-0.5 h-4 w-4 shrink-0" aria-hidden /> {e.place}</p>}
      <p className="text-sm text-navy/60">
        {[e.how ? t(`compete.how.${e.how}`) : null, e.deadline ? t('compete.deadline', { d: e.deadline }) : null].filter(Boolean).join(' · ')}
      </p>
      <div className="flex flex-wrap gap-x-4 gap-y-1 pt-1 text-sm font-semibold text-bronze">
        {e.link && <a href={e.link} target="_blank" rel="noopener noreferrer" className="inline-flex min-h-9 items-center gap-1">{t('compete.details')} <ExternalLink className="h-3.5 w-3.5" aria-hidden /></a>}
        {e.date && left! >= 0 && (planned
          ? <span className="inline-flex min-h-9 items-center text-emerald-700">{t('compete.scheduled')}</span>
          : <button type="button" className="min-h-9" disabled={set.isPending} onClick={() => set.mutate(
              { event_name: e.name, event_date: e.date!, place: e.place ?? null, goal_score: null, goal_rank: null, goal_note: null },
              { onSuccess: () => toast(t('common.saved')), onError: (x) => toast(errorMessage(x, t), 'error') })}>{t('compete.scheduleAdd')}</button>)}
        {boost && e.date && left! > 0 && (preparing
          ? <Link to={boost} className="inline-flex min-h-9 items-center">{t('compete.preparing')}</Link>
          : <Link to={`${boost}?${new URLSearchParams({ event: e.name, date: e.date })}`} className="inline-flex min-h-9 items-center">{t('compete.prepareThis')}</Link>)}
      </div>
    </div>
  )
}
