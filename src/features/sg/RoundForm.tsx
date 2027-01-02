import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Flag, LocateFixed, Minus, Plus, Undo2, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Field, FormError, Input, Select, Textarea } from '@/components/ui/form'
import { errorMessage } from '@/lib/db'
import { cn } from '@/lib/utils'
import { UnitToggle } from '@/features/training/UnitToggle'
import { useUnit } from '@/features/training/units'
import { vnToday } from '@/features/training/planner'
import type { SgRound } from './api'
import { calcHole, holeDone, type Hole, type Lie, type Pos, type Pt } from './engine'
import { COURSE_CARDS } from './courses'
import { CLUBS, clubOf, fillFromPin, shotYards, startPt, useGps, WEAK, yards } from './gps'
import { DistInput, HoleStrip, tone, useNum } from './parts'

const LIES: Lie[] = ['F', 'R', 'S', 'X']
const blank = (): Hole => ({ par: 4, len: null, pos: [], onGreen: null, fp: null, putts: 2 })
/** gone: các cú vừa xoá (hố, vị trí, nội dung), giữ trên máy để khôi phục, không gửi lên máy chủ */
export type Draft = SgRound & { cur: number; editing: boolean; gone?: { h: number; i: number; p: Pos }[] }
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
  const { sgn, long, uLong, metre } = useNum()
  const gps = useGps()
  const unit = useUnit()
  // Bản đang nhập trên máy luôn mới hơn: có mạng lại, trang dựng lại thì không mất hố vừa nhập
  const [d, setD] = useState(() => { const s = loadDraft(studentId); return s?.id === start.id ? s : start })
  const [busy, setBusy] = useState(false)
  const [discard, setDiscard] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [marking, setMarking] = useState(false)
  const [gpsMiss, setGpsMiss] = useState(false)
  const [tick, setTick] = useState(0)
  const [adding, setAdding] = useState(false)
  const h = d.holes[d.cur]
  const set = (p: Partial<Draft>) => setD((x) => ({ ...x, ...p }))
  const setHole = (p: Partial<Hole>) => setD((x) => ({ ...x, holes: x.holes.map((y, i) => (i === x.cur ? { ...y, ...p } : y)) }))
  /** Chấm một điểm GPS rồi ghi vào đúng hố lúc bấm. need: không có vị trí thì thôi, không ghi gì. */
  const mark = async (apply: (y: Hole, g: Pt | undefined) => Hole, need = false) => {
    const at = d.cur
    setGpsMiss(false)
    let g: Pt | null = null
    if (gps.on) {
      setMarking(true)
      g = await gps.take()
      setMarking(false)
      if (!g) setGpsMiss(true)
    }
    if (!g && need) return
    setD((x) => ({ ...x, holes: x.holes.map((y, i) => (i === at ? fillFromPin(apply(y, g ?? undefined)) : y)) }))
    setTick((n) => n + 1)
  }
  const setClub = (i: number, c: string | undefined) => setHole(i === 0 ? { c } : { pos: h.pos.map((y, j) => (j === i - 1 ? { ...y, c } : y)) })
  const removePos = (i: number) => { setD((x) => ({ ...x, gone: [...(x.gone ?? []), { h: x.cur, i, p: x.holes[x.cur].pos[i] }].slice(-20), holes: x.holes.map((y, j) => (j === x.cur ? { ...y, pos: y.pos.filter((_, k) => k !== i) } : y)) })); setTick((n) => n + 1) }
  const putPos = (y: Hole, i: number, p: Pos): Hole => ({ ...y, pos: [...y.pos.slice(0, i), p, ...y.pos.slice(i)] })
  // Cú xoá sau cùng của hố đang mở: bấm Hoàn tác là về đúng chỗ cũ, còn nguyên gậy, khoảng cách và điểm GPS
  const last = (d.gone ?? []).filter((x) => x.h === d.cur).at(-1)
  const undoPos = () => { if (!last) return; setD((x) => ({ ...x, gone: x.gone?.filter((y) => y !== last), holes: x.holes.map((y, j) => (j === last.h ? putPos(y, last.i, last.p) : y)) })); setTick((n) => n + 1) }
  const insertPos = (i: number) => { setHole(putPos(h, i, { lie: 'F', d: null })); setAdding(false); setTick((n) => n + 1) }
  useEffect(() => storeDraft(studentId, d), [studentId, d])

  const done = d.holes.filter(holeDone).length
  const calc = holeDone(h) ? calcHole(h) : null
  // Sân đã chơi: lấy lại par và chiều dài từ vòng gần nhất cùng sân, cùng tee
  const courses = [...new Map(rounds.filter((r) => r.course).map((r) => [`${r.course} · ${r.tee}`, r])).entries()]
  const fill = (course: string, tee: string, holes: Pick<Hole, 'par' | 'len'>[]) => { set({ course, tee, cur: 0, holes: holes.map((x, i) => ({ ...(d.holes[i] ?? blank()), par: x.par, len: x.len, lenA: undefined })) }); setTick((n) => n + 1) }
  const pickCourse = (v: string) => {
    const r = courses.find(([k]) => k === v)?.[1]
    if (r) { fill(r.course, r.tee, r.holes); return }
    for (const c of COURSE_CARDS) for (const x of c.tees) if (v === `card:${c.id}:${x.tee}`) fill(c.course, x.tee, x.len.map((len, i) => ({ par: c.par[i], len })))
  }
  const move = (i: number) => { setAdding(false); set({ cur: i }); document.getElementById('sg-hole')?.scrollIntoView({ block: 'start' }) }
  const id = `${unit}-${d.cur}-${d.course}-${d.holes.length}-${tick}`
  const from = startPt(h, h.pos.length)
  const err = (e: number) => (metre ? `${e} m` : `${Math.round(e / 0.9144)} yd`)
  const weak = [h.g, ...h.pos.map((p) => p.g), h.gg, h.pin].some((g) => g && g.e > WEAK)
  /** Chọn gậy của cú i và độ dài đo được */
  const shotLine = (i: number) => {
    const y = shotYards(h, i)
    return (
      <div className="flex items-center justify-between gap-3">
        <span className="flex items-center gap-2 text-sm font-semibold whitespace-nowrap">{t('sg.shotN', { n: i + 1 })}
          <Select className="w-32" aria-label={t('sg.clubFor', { n: i + 1 })} value={clubOf(h, i) ?? ''} onChange={(e) => setClub(i, e.target.value || undefined)}>
            <option value="">{t('sg.club')}</option>
            {CLUBS.map((c) => <option key={c} value={c}>{c}</option>)}
          </Select>
        </span>
        {y != null && <b className="text-lg whitespace-nowrap tabular-nums">{long(y)} {uLong}</b>}
      </div>
    )
  }

  const insertHere = (i: number) => adding && <Button size="sm" variant="outline" className="w-full" onClick={() => insertPos(i)}><Plus className="h-4 w-4" /> {t('sg.insertHere', { n: i + 1 })}</Button>

  const submit = async () => {
    setError(null)
    if (!navigator.onLine) { setError(t('sg.offlineSave')); return }
    setBusy(true)
    try {
      const { cur: _c, editing: _e, gone: _g, ...round } = d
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
        {!d.editing && (
          <Field label={t('sg.savedCourse')}>
            <Select value="" onChange={(e) => pickCourse(e.target.value)}>
              <option value="">{t('sg.savedCoursePick')}</option>
              {courses.length > 0 && <optgroup label={t('sg.playedCourses')}>{courses.map(([k, r]) => <option key={k} value={k}>{[r.course, r.tee].filter(Boolean).join(' · ')}</option>)}</optgroup>}
              {COURSE_CARDS.map((c) => <optgroup key={c.id} label={`${c.event} · ${c.course}`}>{c.tees.map((x) => <option key={x.tee} value={`card:${c.id}:${x.tee}`}>{t('sg.cardTee', { tee: x.tee, d: long(x.len.reduce((m, n) => m + n, 0)), u: uLong })}</option>)}</optgroup>)}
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
        <div className="space-y-2 rounded-xl bg-navy/5 p-3">
          <div className="flex items-center justify-between gap-3">
            <span className="flex items-center gap-2 font-semibold"><LocateFixed className="h-5 w-5 text-bronze" /> {t('sg.gps.title')}</span>
            <button type="button" aria-pressed={gps.on} className={pill(gps.on)} onClick={() => gps.setOn(!gps.on)}>{t(gps.on ? 'sg.gps.on' : 'sg.gps.turnOn')}</button>
          </div>
          {!gps.on ? <p className="text-sm text-navy/65">{t('sg.gps.intro')}</p> : (
            <>
              <p className="text-sm text-navy/70" role="status">{marking ? t('sg.gps.marking') : gps.error ? t(`sg.gps.err.${gps.error}`) : gps.now ? t('sg.gps.ready', { e: err(gps.now.e) }) : t('sg.gps.wait')}</p>
              {gps.now && from && h.onGreen == null && <p className="flex items-baseline justify-between gap-3"><span className="text-sm">{t('sg.gps.live')}</span><b className="text-3xl whitespace-nowrap tabular-nums">{long(Math.round(yards(from, gps.now)))} {uLong}</b></p>}
              <div className="flex flex-wrap items-center gap-2">
                <Button size="sm" variant={h.g ? 'outline' : 'primary'} disabled={marking} onClick={() => void mark((y, g) => ({ ...y, g }), true)}>{t(h.g ? 'sg.gps.teeAgain' : 'sg.gps.tee')}</Button>
              </div>
              {gpsMiss && <p className="text-sm font-semibold text-red-700">{t('sg.gps.miss')}</p>}
              {weak && <p className="text-sm text-red-700">{t('sg.gps.weak')}</p>}
            </>
          )}
        </div>
        <div className="flex items-center justify-between gap-3">
          <span>{t('sg.holeLength')}</span>
          <DistInput key={id} value={h.len} onChange={(len) => setHole({ len, lenA: undefined, pos: h.pos.map((p) => (p.lie === 'T' ? { ...p, d: len } : p)) })} label={t('sg.holeLength')} />
        </div>
        {h.lenA && <p className="text-sm text-navy/65">{t('sg.gps.lenAuto')}</p>}
        {h.pos.map((p, i) => (
          <div key={`${id}-${h.pos.length}-${i}`} className="space-y-2 border-t border-navy/10 pt-3">
            {insertHere(i)}
            {shotLine(i)}
            <div className="flex items-center gap-2">
              <span className="text-sm font-semibold whitespace-nowrap">{t('sg.afterShot', { n: i + 1 })}</span>
              <Select className="min-w-0 flex-1" aria-label={t('sg.afterShot', { n: i + 1 })} value={p.lie} onChange={(e) => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, lie: e.target.value as Lie } : y)) })}>
                {(['F', 'R', 'S', 'X', 'T'] as Lie[]).map((l) => <option key={l} value={l}>{t(`sg.lie.${l}`)}</option>)}
              </Select>
              <DistInput value={p.d} autoFocus={!gps.on && p.d == null && i === h.pos.length - 1} label={t('sg.toPin')} onChange={(v) => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, d: v, a: undefined } : y)) })} />
            </div>
            <div className="flex justify-between">
              <button type="button" aria-pressed={Boolean(p.pen)} onClick={() => setHole({ pos: h.pos.map((y, j) => (j === i ? { ...y, pen: y.pen ? 0 : 1 } : y)) })} className={cn('min-h-9 rounded-full px-3 text-sm font-semibold ring-1', p.pen ? 'bg-red-50 text-red-800 ring-red-300' : 'text-navy/60 ring-navy/15')}>{t('sg.penalty')}</button>
              {gps.on && p.lie !== 'T' && <button type="button" disabled={marking} className="min-h-9 px-2 text-sm font-semibold text-bronze disabled:opacity-40" onClick={() => void mark((y, g) => ({ ...y, pos: y.pos.map((z, j) => (j === i ? { ...z, g } : z)) }), true)}>{t(p.g ? 'sg.gps.again' : 'sg.gps.here')}</button>}
              <button type="button" aria-label={t('common.remove')} className="grid h-9 w-9 place-items-center text-navy/50" onClick={() => removePos(i)}><X className="h-5 w-5" /></button>
            </div>
          </div>
        ))}
        {last && (
          <div role="status" className="flex items-center justify-between gap-3 rounded-xl bg-amber-50 p-3 ring-1 ring-amber-300">
            <span className="text-sm font-semibold">{t('sg.removedShot', { n: last.i + 1 })}</span>
            <Button size="sm" onClick={undoPos}><Undo2 className="h-4 w-4" /> {t('sg.undoRemove')}</Button>
          </div>
        )}
        {insertHere(h.pos.length)}
        {(h.pos.length > 0 || h.onGreen != null) && <Button size="sm" variant="outline" className="w-full" aria-pressed={adding} onClick={() => setAdding(!adding)}>{adding ? t('sg.insertStop') : <><Plus className="h-4 w-4" /> {t('sg.insertShot')}</>}</Button>}
        {h.onGreen == null ? (
          <div className="space-y-2 border-t border-navy/10 pt-3">
            {shotLine(h.pos.length)}
            <p className="font-semibold">{t(gps.on ? 'sg.gps.whereNow' : 'sg.whereNow', { n: h.pos.length + 1 })}</p>
            <div className="flex flex-wrap gap-2">
              {LIES.map((l) => <Button key={l} size="sm" variant="outline" disabled={marking} onClick={() => void mark((y, g) => ({ ...y, pos: [...y.pos, { lie: l, d: null, g }] }))}>{t(`sg.lie.${l}`)}</Button>)}
              {h.pos.length === 0 && <Button size="sm" variant="outline" onClick={() => setHole({ pos: [{ lie: 'T', d: h.len, pen: 1 }] })}>{t('sg.lostBall')}</Button>}
            </div>
            <div className="flex gap-2"><Button size="sm" disabled={marking} onClick={() => void mark((y, gg) => ({ ...y, onGreen: true, putts: Math.max(1, y.putts), gg }))}>{t('sg.onGreen')}</Button><Button size="sm" variant="ghost" onClick={() => setHole({ onGreen: false, putts: 0, fp: null })}>{t('sg.holedOut')}</Button></div>
          </div>
        ) : (
          <div className="space-y-3 border-t border-navy/10 pt-3">
            {shotLine(h.pos.length)}
            {gps.on && (
              <div className="space-y-2 rounded-xl bg-navy/5 p-3">
                <Button size="sm" variant={h.pin ? 'outline' : 'primary'} disabled={marking} onClick={() => void mark((y, g) => ({ ...y, pin: g }), true)}><Flag className="h-4 w-4" /> {t(h.pin ? 'sg.gps.pinAgain' : 'sg.gps.pin')}</Button>
                {!h.pin && <p className="text-sm text-navy/70">{t('sg.gps.pinHint')}</p>}
              </div>
            )}
            {h.onGreen ? (
              <>
                <div className="flex items-center justify-between gap-3"><span>{t('sg.firstPutt')}</span><DistInput key={`${id}-p`} putt value={h.fp} autoFocus={!gps.on && h.fp == null} onChange={(fp) => setHole({ fp })} label={t('sg.firstPutt')} /></div>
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
            <Button size="sm" variant="ghost" onClick={() => setHole({ onGreen: null, gg: undefined })}>{t('sg.notYet')}</Button>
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
