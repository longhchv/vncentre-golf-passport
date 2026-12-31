import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Minus, Plus, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Field, FormError, Input, Select, Textarea } from '@/components/ui/form'
import { errorMessage } from '@/lib/db'
import { cn } from '@/lib/utils'
import { UnitToggle } from '@/features/training/UnitToggle'
import { useUnit } from '@/features/training/units'
import { vnToday } from '@/features/training/planner'
import type { SgRound } from './api'
import { calcHole, holeDone, type Hole, type Lie } from './engine'
import { DistInput, HoleStrip, tone, useNum } from './parts'

const LIES: Lie[] = ['F', 'R', 'S', 'X']
const blank = (): Hole => ({ par: 4, len: null, pos: [], onGreen: null, fp: null, putts: 2 })
export type Draft = SgRound & { cur: number; editing: boolean }
export const newDraft = (): Draft => ({ id: crypto.randomUUID(), played_on: vnToday(), course: '', tee: '', kind: 'practice', holes: Array.from({ length: 18 }, blank), note: null, cur: 0, editing: false })
export const editDraft = (r: SgRound): Draft => ({ ...structuredClone(r), cur: 0, editing: true })

const key = (id: string) => `gp-sg-draft-${id}`
export function loadDraft(studentId: string): Draft | null {
  try { return JSON.parse(localStorage.getItem(key(studentId)) ?? 'null') as Draft | null } catch { return null }
}
export function storeDraft(studentId: string, d: Draft | null) {
  try { if (d) localStorage.setItem(key(studentId), JSON.stringify(d)); else localStorage.removeItem(key(studentId)) } catch { /* không có bộ nhớ: chỉ giữ trong phiên */ }
}

const pill = (on: boolean) => cn('min-h-10 rounded-full px-4 text-sm font-semibold', on ? 'bg-navy text-white' : 'bg-white text-navy/70 ring-1 ring-navy/15')

/** Nhập một vòng theo từng cú: bóng dừng ở đâu, còn cách cờ bao nhiêu; lên green thì cự ly putt đầu và số putt. */
export function RoundForm({ studentId, start, rounds, onSave, onClose }: { studentId: string; start: Draft; rounds: SgRound[]; onSave: (r: SgRound) => Promise<unknown>; onClose: () => void }) {
  const { t } = useTranslation()
  const { sgn } = useNum()
  const unit = useUnit()
  const [d, setD] = useState(start)
  const [busy, setBusy] = useState(false)
  const [discard, setDiscard] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const h = d.holes[d.cur]
  const set = (p: Partial<Draft>) => setD((x) => ({ ...x, ...p }))
  const setHole = (p: Partial<Hole>) => setD((x) => ({ ...x, holes: x.holes.map((y, i) => (i === x.cur ? { ...y, ...p } : y)) }))
  useEffect(() => storeDraft(studentId, d), [studentId, d])

  const done = d.holes.filter(holeDone).length
  const calc = holeDone(h) ? calcHole(h) : null
  // Sân đã chơi: lấy lại par và chiều dài từ vòng gần nhất cùng sân, cùng tee
  const courses = [...new Map(rounds.filter((r) => r.course).map((r) => [`${r.course} · ${r.tee}`, r])).entries()]
  const fill = (r: SgRound) => set({ course: r.course, tee: r.tee, cur: 0, holes: r.holes.map((x, i) => ({ ...(d.holes[i] ?? blank()), par: x.par, len: x.len })) })
  const move = (i: number) => { set({ cur: i }); document.getElementById('sg-hole')?.scrollIntoView({ block: 'start' }) }
  const id = `${unit}-${d.cur}-${d.course}-${d.holes.length}`

  const submit = async () => {
    setBusy(true)
    setError(null)
    try {
      const { cur: _c, editing: _e, ...round } = d
      await onSave(round)
      storeDraft(studentId, null)
    } catch (e) {
      setError(errorMessage(e, t))
      setBusy(false)
    }
  }

  return (
    <div className="space-y-4">
      <Card className="space-y-4 p-4">
        <div className="flex items-center justify-between gap-3">
          <h2 className="text-lg font-bold">{t(d.editing ? 'sg.editRound' : 'sg.newRound')}</h2>
          {discard ? (
            <span className="flex gap-2"><Button size="sm" onClick={() => { storeDraft(studentId, null); onClose() }}>{t('sg.discardYes')}</Button><Button size="sm" variant="outline" onClick={() => setDiscard(false)}>{t('sg.keep')}</Button></span>
          ) : <Button size="sm" variant="ghost" onClick={() => setDiscard(true)}>{t('sg.discard')}</Button>}
        </div>
        {courses.length > 0 && !d.editing && (
          <Field label={t('sg.savedCourse')}>
            <Select value="" onChange={(e) => { const r = courses.find(([k]) => k === e.target.value)?.[1]; if (r) fill(r) }}>
              <option value="">{t('sg.savedCoursePick')}</option>
              {courses.map(([k, r]) => <option key={k} value={k}>{[r.course, r.tee].filter(Boolean).join(' · ')}</option>)}
            </Select>
          </Field>
        )}
        <div className="grid grid-cols-2 gap-3">
          <Field label={t('sg.course')} className="col-span-2"><Input value={d.course} maxLength={120} onChange={(e) => set({ course: e.target.value })} /></Field>
          <Field label={t('sg.date')}><Input type="date" max={vnToday()} value={d.played_on} onChange={(e) => e.target.value && set({ played_on: e.target.value })} /></Field>
          <Field label={t('sg.tee')}><Input value={d.tee} maxLength={40} onChange={(e) => set({ tee: e.target.value })} /></Field>
        </div>
        <div className="flex flex-wrap gap-2">
          {(['practice', 'tournament'] as const).map((k) => <button key={k} type="button" aria-pressed={d.kind === k} className={pill(d.kind === k)} onClick={() => set({ kind: k })}>{t(`sg.kind.${k}`)}</button>)}
          {[9, 18].map((n) => <button key={n} type="button" aria-pressed={d.holes.length === n} className={pill(d.holes.length === n)} onClick={() => set({ holes: n === 9 ? d.holes.slice(0, 9) : [...d.holes, ...Array.from({ length: 18 - d.holes.length }, blank)], cur: Math.min(d.cur, n - 1) })}>{t('sg.nHoles', { n })}</button>)}
          <UnitToggle />
        </div>
      </Card>

      <Card id="sg-hole" className="scroll-mt-20 space-y-4 p-4">
        <div className="-mx-4 overflow-x-auto px-4"><div className="flex w-max gap-1.5 pb-1">
          {d.holes.map((x, i) => <button key={i} type="button" onClick={() => move(i)} aria-current={i === d.cur} aria-label={t('sg.holeN', { n: i + 1 })} className={cn('h-10 w-10 rounded-full text-sm font-semibold tabular-nums ring-1', i === d.cur ? 'bg-navy text-white ring-navy' : holeDone(x) ? 'bg-emerald-100 text-emerald-800 ring-emerald-600' : 'bg-white ring-navy/15')}>{i + 1}</button>)}
        </div></div>
        <div className="flex items-center justify-between gap-2">
          <h3 className="text-lg font-bold">{t('sg.holeN', { n: d.cur + 1 })}</h3>
          <div className="flex gap-1.5">{[3, 4, 5].map((p) => <button key={p} type="button" aria-pressed={h.par === p} className={pill(h.par === p)} onClick={() => setHole({ par: p })}>Par {p}</button>)}</div>
        </div>
        <div className="flex items-center justify-between gap-3">
          <span>{t('sg.holeLength')}</span>
          <DistInput key={id} value={h.len} onChange={(len) => setHole({ len, pos: h.pos.map((p) => (p.lie === 'T' ? { ...p, d: len } : p)) })} label={t('sg.holeLength')} />
        </div>
        {h.pos.map((p, i) => (
          <div key={`${id}-${h.pos.length}-${i}`} className="space-y-2 border-t border-navy/10 pt-3">
            <div className="flex items-center gap-2">
              <span className="text-sm font-semibold whitespace-nowrap">{t('sg.afterShot', { n: i + 1 })}</span>
              <Select className="min-w-0 flex-1" aria-label={t('sg.afterShot', { n: i + 1 })} value={p.lie} onChange={(e) => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, lie: e.target.value as Lie } : y)) })}>
                {(['F', 'R', 'S', 'X', 'T'] as Lie[]).map((l) => <option key={l} value={l}>{t(`sg.lie.${l}`)}</option>)}
              </Select>
              <DistInput value={p.d} autoFocus={p.d == null && i === h.pos.length - 1} label={t('sg.toPin')} onChange={(v) => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, d: v } : y)) })} />
            </div>
            <div className="flex justify-between">
              <button type="button" aria-pressed={Boolean(p.pen)} onClick={() => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, pen: y.pen ? 0 : 1 } : y)) })} className={cn('min-h-9 rounded-full px-3 text-sm font-semibold ring-1', p.pen ? 'bg-red-50 text-red-800 ring-red-300' : 'text-navy/60 ring-navy/15')}>{t('sg.penalty')}</button>
              <button type="button" aria-label={t('common.remove')} className="grid h-9 w-9 place-items-center text-navy/50" onClick={() => setHole({ pos: h.pos.filter((_, j) => j !== i) })}><X className="h-5 w-5" /></button>
            </div>
          </div>
        ))}
        {h.onGreen == null ? (
          <div className="space-y-2 border-t border-navy/10 pt-3">
            <p className="font-semibold">{t('sg.whereNow', { n: h.pos.length + 1 })}</p>
            <div className="flex flex-wrap gap-2">
              {LIES.map((l) => <Button key={l} size="sm" variant="outline" onClick={() => setHole({ pos: [...h.pos, { lie: l, d: null }] })}>{t(`sg.lie.${l}`)}</Button>)}
              {h.pos.length === 0 && <Button size="sm" variant="outline" onClick={() => setHole({ pos: [{ lie: 'T', d: h.len, pen: 1 }] })}>{t('sg.lostBall')}</Button>}
            </div>
            <div className="flex gap-2"><Button size="sm" onClick={() => setHole({ onGreen: true, putts: Math.max(1, h.putts) })}>{t('sg.onGreen')}</Button><Button size="sm" variant="ghost" onClick={() => setHole({ onGreen: false, putts: 0, fp: null })}>{t('sg.holedOut')}</Button></div>
          </div>
        ) : (
          <div className="space-y-3 border-t border-navy/10 pt-3">
            {h.onGreen ? (
              <>
                <div className="flex items-center justify-between gap-3"><span>{t('sg.firstPutt')}</span><DistInput key={`${id}-p`} putt value={h.fp} autoFocus={h.fp == null} onChange={(fp) => setHole({ fp })} label={t('sg.firstPutt')} /></div>
                <div className="flex items-center justify-between gap-3">
                  <span>{t('sg.putts')}</span>
                  <span className="flex items-center gap-1">
                    <Button size="sm" variant="outline" aria-label={t('sg.fewer')} disabled={h.putts <= 1} onClick={() => setHole({ putts: h.putts - 1 })}><Minus className="h-4 w-4" /></Button>
                    <b className="w-10 text-center text-xl tabular-nums">{h.putts}</b>
                    <Button size="sm" variant="outline" aria-label={t('sg.moreP')} disabled={h.putts >= 9} onClick={() => setHole({ putts: h.putts + 1 })}><Plus className="h-4 w-4" /></Button>
                  </span>
                </div>
              </>
            ) : <p>{t('sg.holedFrom', { n: h.pos.length + 1 })}</p>}
            <Button size="sm" variant="ghost" onClick={() => setHole({ onGreen: null })}>{t('sg.notYet')}</Button>
          </div>
        )}
        <div className="rounded-xl bg-navy/5 p-2"><HoleStrip hole={h} /></div>
        {calc ? <p className="flex justify-between gap-3"><b>{t('sg.nStrokes', { n: calc.strokes })} ({calc.toPar > 0 ? '+' : ''}{calc.toPar})</b><b className={tone(calc.sg.total)}>{sgn(calc.sg.total)} {t('sg.vsTour')}</b></p>
          : <p className="text-sm text-navy/60">{t('sg.holeTodo')}</p>}
        <div className="flex justify-between gap-2">
          <Button variant="outline" disabled={d.cur === 0} onClick={() => move(d.cur - 1)}>{t('sg.prevHole')}</Button>
          <Button disabled={d.cur === d.holes.length - 1} onClick={() => move(d.cur + 1)}>{t('sg.nextHole')}</Button>
        </div>
      </Card>

      <Card className="space-y-3 p-4">
        <Field label={t('sg.note')}><Textarea maxLength={1000} value={d.note ?? ''} onChange={(e) => set({ note: e.target.value })} /></Field>
        <p className="text-sm text-navy/65">{t('sg.doneCount', { n: done, total: d.holes.length })}</p>
        <FormError message={error} />
        <Button size="full" disabled={!done || busy} onClick={() => void submit()}>{t('sg.saveRound')}</Button>
      </Card>
    </div>
  )
}
