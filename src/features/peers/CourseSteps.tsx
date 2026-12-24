/** Đường ra sân cho bạn mới chơi (bậc 1–7) và thẻ "Nên tập gì trước?". Logic ở course.ts. */
import { useState } from 'react'
import { Link } from 'react-router'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { Check, ChevronRight, Flag, Target } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { useToast } from '@/components/ui/toast'
import { useBenchmarks, useHandicapIndex, useRounds } from '@/features/training/api'
import { useUnit } from '@/features/training/units'
import { errorMessage } from '@/lib/db'
import { supabase } from '@/lib/supabase'
import { cn } from '@/lib/utils'
import { courseFor, focusOf, STEPS } from './course'
import type { Club, Sex } from './peers'

function useLength() {
  const { t, i18n } = useTranslation()
  const unit = useUnit()
  const u = t(`training.unit.${unit}`).toLowerCase()
  const show = (y: number, step = 1) => (Math.round((unit === 'metre' ? y * 0.9144 : y) / step) * step).toLocaleString(i18n.language === 'en' ? 'en' : 'vi')
  return { u, show }
}

export function CourseSteps({ studentId, sex, years, driver, canEdit, trainingTo }: { studentId: string; sex: Sex; years: number; driver: number | null; canEdit: boolean; trainingTo: string }) {
  const { t } = useTranslation()
  const { u, show } = useLength()
  const toast = useToast()
  const qc = useQueryClient()
  const key = ['course_step', studentId]
  const q = useQuery({
    queryKey: key,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('course_step_get', { p_student_id: studentId })
      if (error) throw error
      return Number(data ?? 0)
    },
  })
  const save = useMutation({
    mutationFn: async (step: number) => {
      const { error } = await supabase!.rpc('course_step_set', { p_student_id: studentId, p_step: step })
      if (error) throw error
      return step
    },
    onSuccess: (step) => { qc.setQueryData(key, step); setOpen(null) },
    onError: (e) => toast(errorMessage(e, t)),
  })
  const [open, setOpen] = useState<number | null>(null)
  if (q.data == null) return null
  const done = q.data
  const shown = open ?? done + 1
  const c = courseFor(sex, years, driver)
  return (
    <Card className="space-y-3 p-4">
      <h2 className="flex items-start gap-2 text-lg font-bold"><Flag className="mt-1 h-5 w-5 shrink-0 text-bronze" aria-hidden /> {t('peers.course.title')}</h2>
      <p className="text-sm text-navy/70">{t('peers.course.intro')}</p>
      <p className="font-semibold">{done >= STEPS ? t('peers.course.all') : t('peers.course.now', { n: done + 1 })}</p>
      <ol className="space-y-2">
        {Array.from({ length: STEPS }, (_, i) => i + 1).map((n) => {
          const y = [25, 50, 100][n - 1]
          const is = shown === n
          return (
            <li key={n} className={cn('rounded-xl border', n === done + 1 ? 'border-gold bg-gold/10' : 'border-navy/10')}>
              <button type="button" aria-expanded={is} onClick={() => setOpen(is ? 0 : n)} className="flex min-h-12 w-full items-center gap-3 px-3 py-2 text-left">
                <span className={cn('flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-sm font-bold', n <= done ? 'bg-emerald-700 text-white' : n === done + 1 ? 'bg-gold text-navy' : 'bg-navy/10')}>
                  {n <= done ? <Check className="h-4 w-4" aria-label={t('peers.course.done')} /> : n}
                </span>
                <span className="flex-1 font-semibold">{t(`peers.course.s${n}.t`, { y: y ? `${show(y)} ${u}` : '' })}</span>
                <ChevronRight className={cn('h-4 w-4 shrink-0 text-navy/40 transition-transform', is && 'rotate-90')} aria-hidden />
              </button>
              {is && (
                <div className="space-y-1.5 px-3 pb-3 text-sm">
                  {([['goal', 'g'], ['train', 'p'], ['learn', 'l']] as const).map(([k, f]) => (
                    <p key={k}><span className="font-semibold">{t(`peers.course.${k}`)}:</span> {t(`peers.course.s${n}.${f}`)}</p>
                  ))}
                  <Link to={trainingTo} className="inline-flex min-h-11 items-center gap-1 font-semibold text-bronze">{t('peers.course.toTraining')} <ChevronRight className="h-4 w-4" aria-hidden /></Link>
                  {canEdit && n > done && <Button type="button" className="w-full" disabled={save.isPending} onClick={() => save.mutate(n)}>{t('peers.course.mark')}</Button>}
                  {canEdit && n === done && <button type="button" disabled={save.isPending} onClick={() => save.mutate(n - 1)} className="block min-h-11 font-semibold text-navy/60 underline">{t('peers.course.undo', { n })}</button>}
                </div>
              )}
            </li>
          )
        })}
      </ol>
      <div className="space-y-1 text-sm">
        <p className="font-semibold">{c.own ? t('peers.course.tee', { a: show(c.own9!, 50), b: show(c.own, 50), u }) : t('peers.course.teeNone')}</p>
        <p className="text-navy/70">{t('peers.course.teeAge', { n: show(c.age, 50), u })}</p>
      </div>
      <p className="text-xs text-navy/55">{t('peers.course.note')}</p>
    </Card>
  )
}

export function FocusCard({ studentId, sex, age, clubs, trainingTo }: { studentId: string; sex: Sex; age: number; clubs: Partial<Record<Club, number>>; trainingTo: string }) {
  const { t, i18n } = useTranslation()
  const { u, show } = useLength()
  const rounds = useRounds(studentId)
  const marks = useBenchmarks()
  const hcp = useHandicapIndex(studentId)
  if (age < 6 || age >= 19) return null
  const list = focusOf(sex, age, clubs, rounds.data ?? [], marks.data ?? [], hcp.data?.handicap_index ?? null)
  const n = (x: number) => x.toLocaleString(i18n.language === 'en' ? 'en' : 'vi', { maximumFractionDigits: 1 })
  return (
    <Card className="space-y-2 p-4">
      <h2 className="flex items-center gap-2 text-lg font-bold"><Target className="h-5 w-5 text-bronze" aria-hidden /> {t('peers.focus.title')}</h2>
      {list.length ? (
        <ol className="list-decimal space-y-1 pl-5">
          {list.map((f) => (
            <li key={f.kind === 'club' ? f.club : f.stat}>
              {f.kind === 'club' ? t('peers.focus.club', { c: t(`training.clubs.code.${f.club}`), a: show(f.yards), b: show(f.goal), u }) : t(`peers.focus.${f.stat}`, { a: n(f.value), b: n(f.goal) })}
            </li>
          ))}
        </ol>
      ) : <p className="text-navy/75">{Object.keys(clubs).length ? t('peers.focus.ok') : t('peers.focus.empty')}</p>}
      <Link to={trainingTo} className="inline-flex min-h-11 items-center gap-1 text-sm font-semibold text-bronze">{t('peers.course.toTraining')} <ChevronRight className="h-4 w-4" aria-hidden /></Link>
      <p className="text-xs text-navy/55">{t('peers.focus.rounds')}</p>
    </Card>
  )
}
