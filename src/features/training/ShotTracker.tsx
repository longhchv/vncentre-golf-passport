import { useTranslation } from 'react-i18next'
import { Check, Undo2, X } from 'lucide-react'
import { cn } from '@/lib/utils'
import { hits } from './junior'

/**
 * Ghi từng quả: bấm Đạt / Trượt sau mỗi cú đánh, mỗi quả một ô (xanh = đạt, đỏ = trượt), app tự cộng.
 * Bấm lại vào một ô đã ghi để đổi. Bài nhiều hơn SHOT_MAX quả (junior.ts) vẫn dùng ô số.
 */
export function ShotTracker({ shots, attempts, target, onChange, label, active = true, onActivate }: {
  shots: boolean[]; attempts: number; target?: number; onChange: (s: boolean[]) => void; label: string; active?: boolean; onActivate?: () => void
}) {
  const { t } = useTranslation()
  const made = hits(shots)
  const full = shots.length >= attempts
  const add = (ok: boolean) => { if (!full) onChange([...shots, ok]) }
  const ok = target != null && made >= target
  return (
    <div className="space-y-3" role="group" aria-label={label}>
      <div className="flex flex-wrap gap-2">
        {Array.from({ length: attempts }, (_, i) => {
          const s = shots[i]
          if (s === undefined) {
            const next = active && i === shots.length
            return (
              <span key={i} className={cn('flex h-11 w-11 items-center justify-center rounded-full border-2 border-dashed text-sm font-semibold',
                next ? 'border-bronze bg-gold/20 text-navy' : 'border-navy/20 text-navy/50')}>{i + 1}</span>
            )
          }
          const name = t('training.shot.edit', { n: i + 1, r: t(s ? 'training.shot.hit' : 'training.shot.miss') })
          return (
            <button key={i} type="button" aria-label={name} title={name} onClick={() => onChange(shots.map((v, j) => (j === i ? !v : v)))}
              className={cn('flex h-11 w-11 items-center justify-center rounded-full text-white shadow-sm', s ? 'bg-emerald-600' : 'bg-red-600')}>
              {s ? <Check className="h-6 w-6" strokeWidth={3} aria-hidden /> : <X className="h-6 w-6" strokeWidth={3} aria-hidden />}
            </button>
          )
        })}
      </div>
      {!full && active && (
        <div className="grid grid-cols-2 gap-3">
          <button type="button" onClick={() => add(true)} className="flex min-h-14 items-center justify-center gap-2 rounded-xl bg-emerald-600 text-lg font-bold text-white active:scale-95">
            <Check className="h-6 w-6" strokeWidth={3} aria-hidden /> {t('training.shot.hit')}
          </button>
          <button type="button" onClick={() => add(false)} className="flex min-h-14 items-center justify-center gap-2 rounded-xl bg-red-600 text-lg font-bold text-white active:scale-95">
            <X className="h-6 w-6" strokeWidth={3} aria-hidden /> {t('training.shot.miss')}
          </button>
        </div>
      )}
      <div className="flex min-h-9 flex-wrap items-center justify-between gap-2 text-sm">
        <span aria-live="polite" className={cn('font-semibold', full && target != null ? (ok ? 'text-emerald-800' : 'text-red-700') : 'text-navy/70')}>
          {full
            ? [t('training.shot.result', { made, n: attempts }), target != null ? t(ok ? 'training.shot.ok' : 'training.shot.notYet') : null].filter(Boolean).join(' · ')
            : shots.length ? t('training.shot.progress', { made, n: shots.length }) : t('training.shot.start')}
        </span>
        {shots.length > 0
          ? <button type="button" className="inline-flex min-h-9 items-center gap-1 font-semibold text-bronze" onClick={() => onChange(shots.slice(0, -1))}><Undo2 className="h-4 w-4" aria-hidden /> {t('training.shot.undo')}</button>
          : !active && onActivate && <button type="button" className="min-h-9 font-semibold text-bronze" onClick={onActivate}>{t('training.shot.open')}</button>}
      </div>
      {!full && !active && shots.length > 0 && onActivate && <button type="button" className="min-h-9 text-sm font-semibold text-bronze" onClick={onActivate}>{t('training.shot.open')}</button>}
    </div>
  )
}


/** Từng quả của một lượt đã lưu (chỉ xem). */
export function ShotDots({ shots }: { shots: boolean[] }) {
  const { t } = useTranslation()
  return (
    <span className="inline-flex flex-wrap gap-1" role="img" aria-label={shots.map((s) => t(s ? 'training.shot.hit' : 'training.shot.miss')).join(', ')}>
      {shots.map((s, i) => (
        <span key={i} className={cn('flex h-6 w-6 items-center justify-center rounded-full text-white', s ? 'bg-emerald-600' : 'bg-red-600')}>
          {s ? <Check className="h-4 w-4" strokeWidth={3} aria-hidden /> : <X className="h-4 w-4" strokeWidth={3} aria-hidden />}
        </span>
      ))}
    </span>
  )
}
