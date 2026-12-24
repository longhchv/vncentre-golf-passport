import { useState } from 'react'
import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { Button } from '@/components/ui/button'
import { Badge, Card } from '@/components/ui/card'
import { Field, Input } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'
import { errorMessage } from '@/lib/db'
import { formatDate } from '@/lib/i18nField'
import { daysBetween } from '@/features/training/boost'
import { vnToday } from '@/features/training/planner'
import { useSchedule, useScheduleActions, type ScheduleEntry } from './api'

/** Lịch thi đấu của bạn: các giải đã chọn, mục tiêu từng giải, mở kế hoạch chuẩn bị. */
export function Schedule({ studentId, boost, preparing }: { studentId: string; boost: string | null; preparing: string | null }) {
  const { t } = useTranslation()
  const q = useSchedule(studentId)
  if (q.isPending) return <p className="text-navy/60">{t('common.loading')}</p>
  if (q.isError) return <p className="text-red-700">{t('errors.loadFailed')}</p>
  if (!q.data.length) return <Card className="p-4 text-navy/70">{t('compete.scheduleEmpty')}</Card>
  return (
    <Card className="divide-y divide-navy/10 px-4">
      {q.data.map((e) => <Entry key={e.id} e={e} studentId={studentId} boost={boost} preparing={preparing === e.event_name} />)}
    </Card>
  )
}

export function useGoalText() {
  const { t } = useTranslation()
  return (e: ScheduleEntry) => [
    e.goal_score ? t('compete.goalScoreText', { n: e.goal_score }) : null,
    e.goal_rank ? t('compete.goalRankText', { n: e.goal_rank }) : null,
    e.goal_note,
  ].filter(Boolean).join(' · ')
}

function Entry({ e, studentId, boost, preparing }: { e: ScheduleEntry; studentId: string; boost: string | null; preparing: boolean }) {
  const { t, i18n } = useTranslation()
  const toast = useToast()
  const goalText = useGoalText()
  const { set, remove } = useScheduleActions(studentId)
  const [open, setOpen] = useState(false)
  const [f, setF] = useState({ score: e.goal_score ? String(e.goal_score) : '', rank: e.goal_rank ? String(e.goal_rank) : '', note: e.goal_note ?? '' })
  const left = daysBetween(vnToday(), e.event_date)
  const goal = goalText(e)
  const num = (v: string, min: number, max: number) => v === '' || (/^\d+$/.test(v) && Number(v) >= min && Number(v) <= max)
  const valid = num(f.score, 18, 200) && num(f.rank, 1, 200)
  const onError = (x: unknown) => toast(errorMessage(x, t), 'error')
  return (
    <div className="space-y-2 py-3">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="font-semibold">{e.event_name}</p>
          <p className="text-sm text-navy/65">{[formatDate(e.event_date, i18n.language), e.place].filter(Boolean).join(' · ')}</p>
        </div>
        <Badge tone={left <= 14 ? 'warn' : undefined} className="shrink-0">{left === 0 ? t('compete.today') : t('compete.daysLeft', { n: left })}</Badge>
      </div>
      <p className="text-sm"><span className="font-semibold">{t('compete.goal')}:</span> {goal || t('compete.goalNone')}</p>
      {open && (
        <div className="space-y-3 rounded-xl bg-navy/5 p-3">
          <div className="grid grid-cols-2 gap-3">
            <Field label={t('compete.goalScore')}><Input inputMode="numeric" value={f.score} onChange={(x) => setF({ ...f, score: x.target.value.trim() })} /></Field>
            <Field label={t('compete.goalRank')}><Input inputMode="numeric" value={f.rank} onChange={(x) => setF({ ...f, rank: x.target.value.trim() })} /></Field>
          </div>
          <Field label={t('compete.goalNote')}><Input maxLength={300} value={f.note} onChange={(x) => setF({ ...f, note: x.target.value })} placeholder={t('compete.goalNotePh')} /></Field>
          {!valid && <p className="text-sm text-red-700">{t('compete.goalInvalid')}</p>}
          <Button size="sm" disabled={!valid || set.isPending} onClick={() => set.mutate(
            { event_name: e.event_name, event_date: e.event_date, place: e.place, goal_score: f.score ? Number(f.score) : null, goal_rank: f.rank ? Number(f.rank) : null, goal_note: f.note.trim() || null },
            { onSuccess: () => { setOpen(false); toast(t('common.saved')) }, onError })}>{t('compete.goalSave')}</Button>
        </div>
      )}
      <div className="flex flex-wrap gap-x-4 gap-y-1 text-sm font-semibold text-bronze">
        <button type="button" className="min-h-9" aria-expanded={open} onClick={() => setOpen(!open)}>{goal ? t('compete.goalEdit') : t('compete.goalSet')}</button>
        {boost && left > 0 && <Link className="inline-flex min-h-9 items-center" to={preparing ? boost : `${boost}?${new URLSearchParams({ event: e.event_name, date: e.event_date })}`}>{preparing ? t('compete.preparing') : t('compete.prepareThis')}</Link>}
        <button type="button" className="min-h-9 text-navy/60" disabled={remove.isPending} onClick={() => remove.mutate(e.id, { onError })}>{t('compete.scheduleRemove')}</button>
      </div>
    </div>
  )
}
