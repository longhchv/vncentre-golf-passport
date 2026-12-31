import { useMemo, useState } from 'react'
import { Link, useParams } from 'react-router'
import { useTranslation } from 'react-i18next'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Badge, Card } from '@/components/ui/card'
import { Input } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'
import { errorMessage } from '@/lib/db'
import { formatDate } from '@/lib/i18nField'
import { cn } from '@/lib/utils'
import { UnitToggle } from '@/features/training/UnitToggle'
import { useSgActions, useSgHome, type SgHome, type SgRound } from './api'
import { aggregate, calcRound, defaultTarget, insights, target, type RoundCalc } from './engine'
import { editDraft, loadDraft, newDraft, RoundForm, storeDraft, type Draft } from './RoundForm'
import { clubOf, clubStats, shotYards } from './gps'
import { GapBars, HoleStrip, Ring, Scorecard, tone, Trend, useNum } from './parts'

/** Phân tích thành tích (Strokes Gained) trong hồ sơ vận động viên. Bật / tắt ở Admin → Cấu hình. */
export function ParentSgPage() {
  const { studentId = '' } = useParams()
  return <Sg key={studentId} studentId={studentId} home="/app" />
}
export function StudentSgPage() {
  const { studentId } = useAuth()
  return <Sg studentId={studentId ?? ''} home="/me" />
}

type Row = { r: SgRound; c: RoundCalc }

function Sg({ studentId, home }: { studentId: string; home: string }) {
  const { t } = useTranslation()
  const toast = useToast()
  const q = useSgHome(studentId)
  const act = useSgActions(studentId)
  const [draft, setDraft] = useState<Draft | null>(null)
  const [open, setOpen] = useState<string | null>(null)
  const rows = useMemo<Row[]>(() => (q.data?.rounds ?? []).map((r) => ({ r, c: calcRound(r.holes) })).filter((x) => x.c.played > 0), [q.data])
  const stored = draft ? null : loadDraft(studentId)

  // Trên sân mất sóng: vòng đang nhập dở nằm trên máy nên vẫn mở lại được
  if (!q.data && stored && (q.isError || q.fetchStatus === 'paused')) return <Card className="space-y-3 p-4"><p>{t('sg.offline')}</p><Button onClick={() => setDraft(stored)}>{t('sg.draftResume')}</Button></Card>
  if (!q.data && draft && (q.isError || q.isPending)) return (
    <div className="mx-auto max-w-2xl"><RoundForm studentId={studentId} start={draft} rounds={[]} onClose={() => setDraft(null)} onSave={async (r) => { await act.save.mutateAsync(r); toast(t('common.saved')); setDraft(null) }} /></div>
  )
  if (q.isPending && studentId) return <p className="text-navy/60">{t('common.loading')}</p>
  if (q.isError) return <p className="text-red-700">{t('errors.loadFailed')}</p>
  if (!q.data) return <p className="text-navy/60">{t('sg.closed')}</p>
  const edit = q.data.access === 'edit'
  const detail = rows.find((x) => x.r.id === open)
  const top = () => window.scrollTo(0, 0)

  return (
    <div className="mx-auto max-w-2xl space-y-4">
      {detail && !draft
        ? <button type="button" onClick={() => setOpen(null)} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze"><ChevronLeft className="h-4 w-4" /> {t('sg.title')}</button>
        : <Link to={home} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze"><ChevronLeft className="h-4 w-4" /> {t('parent.nav.home')}</Link>}
      <div>
        <h1 className="text-2xl font-bold">{t('sg.title')}</h1>
        <p className="text-sm text-navy/60">{[q.data.name, q.data.level ? `Level ${q.data.level}` : null].filter(Boolean).join(' · ')}</p>
      </div>
      {draft ? (
        <RoundForm studentId={studentId} start={draft} rounds={q.data.rounds} onClose={() => { setDraft(null); top() }}
          onSave={async (r) => { await act.save.mutateAsync(r); toast(t('common.saved')); setDraft(null); setOpen(r.id); top() }} />
      ) : detail ? (
        <Detail key={detail.r.id} row={detail} edit={edit} onEdit={() => { setDraft(editDraft(detail.r)); top() }}
          onDelete={() => act.remove.mutate(detail.r.id, { onSuccess: () => { setOpen(null); toast(t('common.saved')) }, onError: (e) => toast(errorMessage(e, t), 'error') })} />
      ) : (
        <>
          {edit && (stored ? (
            <Card className="space-y-3 border-gold bg-gold/15 p-4">
              <p className="font-semibold">{t('sg.draftWaiting')}</p>
              <div className="flex flex-wrap gap-2"><Button onClick={() => { setDraft(stored); top() }}>{t('sg.draftResume')}</Button><Button variant="ghost" onClick={() => { storeDraft(studentId, null); setDraft(newDraft()) }}>{t('sg.draftNew')}</Button></div>
            </Card>
          ) : <Button size="full" onClick={() => { setDraft(newDraft()); top() }}>{t('sg.enterRound')}</Button>)}
          {rows.length ? <Overview home={q.data} rows={rows} edit={edit} onOpen={(id) => { setOpen(id); top() }} onGoal={(n) => act.goal.mutate(n, { onSuccess: () => toast(t('common.saved')), onError: (e) => toast(errorMessage(e, t), 'error') })} />
            : <Card className="space-y-2 p-4"><h2 className="font-bold">{t('sg.emptyTitle')}</h2><p className="text-navy/70">{t('sg.emptyBody')}</p></Card>}
        </>
      )}
    </div>
  )
}

function Overview({ home, rows, edit, onOpen, onGoal }: { home: SgHome; rows: Row[]; edit: boolean; onOpen: (id: string) => void; onGoal: (n: number) => void }) {
  const { t, i18n } = useTranslation()
  const { num, sgn, long, uLong } = useNum()
  const [kind, setKind] = useState<'all' | SgRound['kind']>('all')
  const [versus, setVersus] = useState<'goal' | 'self'>('goal')
  const both = new Set(rows.map((x) => x.r.kind)).size > 1
  const list = both && kind !== 'all' ? rows.filter((x) => x.r.kind === kind) : rows
  const hcp = home.target_hcp == null ? defaultTarget(home.level) : Number(home.target_hcp)
  const [goal, setGoal] = useState<string | null>(null)
  const last5 = aggregate(list.slice(-5).map((x) => x.c))
  const self = versus === 'self' && list.length > 1
  const agg = self ? aggregate([list[list.length - 1].c]) : last5
  const ref = self ? aggregate(list.slice(-6, -1).map((x) => x.c)).per18 : target(hcp)
  const ins = insights(agg, ref)
  const total = agg.per18.total - ref.total
  const clubs = clubStats(list.flatMap((x) => x.r.holes))
  const chip = (on: boolean) => cn('min-h-10 rounded-full px-4 text-sm font-semibold', on ? 'bg-navy text-white' : 'bg-white text-navy/70 ring-1 ring-navy/15')
  const g = Number((goal ?? '').replace(',', '.'))
  const saveGoal = () => { if (goal?.trim() && g >= 0 && g <= 54) { onGoal(g); setGoal(null) } }
  return (
    <>
      {both && <div className="flex flex-wrap gap-2">{(['all', 'tournament', 'practice'] as const).map((k) => <button key={k} type="button" aria-pressed={kind === k} className={chip(kind === k)} onClick={() => setKind(k)}>{k === 'all' ? t('common.all') : t(`sg.kind.${k}`)}</button>)}</div>}
      <Card className="space-y-3 bg-navy p-5 text-white">
        <p className="text-sm text-white/75">{self ? t('sg.vsSelf') : t('sg.vsGoal', { h: num(hcp).replace(/[.,]0$/, '') })}</p>
        <p className="text-5xl font-bold text-gold tabular-nums">{sgn(total)} <span className="text-lg font-semibold text-white">{t('sg.perRound')}</span></p>
        <p className="text-sm text-white/75">{t('sg.heroHint', { n: agg.rounds, avg: num(last5.score18) })}</p>
        <div className="flex flex-wrap gap-2">
          {(['goal', 'self'] as const).map((v) => <button key={v} type="button" disabled={v === 'self' && list.length < 2} aria-pressed={versus === v} onClick={() => setVersus(v)} className={cn('min-h-10 rounded-full px-4 text-sm font-semibold disabled:opacity-40', versus === v ? 'bg-gold text-navy' : 'ring-1 ring-white/30')}>{t(`sg.versus.${v}`)}</button>)}
        </div>
      </Card>
      {edit && (goal == null
        ? <button type="button" className="text-sm font-semibold text-bronze" onClick={() => setGoal(String(hcp))}>{t('sg.goalEdit', { h: num(hcp).replace(/[.,]0$/, '') })}</button>
        : <div className="flex items-end gap-2"><label className="flex-1 text-sm font-semibold">{t('sg.goalLabel')}<Input inputMode="decimal" value={goal} onChange={(e) => setGoal(e.target.value)} /></label><Button onClick={saveGoal}>{t('common.save')}</Button><Button variant="ghost" onClick={() => setGoal(null)}>{t('common.cancel')}</Button></div>)}
      <Card className="space-y-3 p-4">
        <h2 className="font-bold">{t('sg.areasTitle')}</h2>
        <GapBars cats={ins.cats} />
        {list.length < 5 && <p className="text-sm text-navy/60">{t('sg.fewRounds', { n: list.length })}</p>}
      </Card>
      <Card className="space-y-3 p-4">
        <h2 className="font-bold">{t('sg.focusTitle')}</h2>
        <p><Badge tone="good">{t('sg.best')}</Badge> {t(`sg.area.${ins.best.area}`)}</p>
        {ins.focus.length === 0 && <p className="text-navy/70">{t('sg.focusNone')}</p>}
        {ins.focus.map((f, i) => (
          <div key={f.band} className="flex gap-3">
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full bg-gold font-bold">{i + 1}</span>
            <div><p className="font-semibold">{t(`sg.band.${f.band}`)}</p><p className="text-sm text-navy/60">{t('sg.focusStat', { n: f.n, v: sgn(f.perShot) })}</p><p className="text-sm">{t(`sg.drill.${f.band}`)}</p></div>
          </div>
        ))}
      </Card>
      <Card className="space-y-3 p-4">
        <h2 className="font-bold">{t('sg.classic')}</h2>
        <div className="grid grid-cols-3 gap-2"><Ring value={last5.fir} label={t('sg.fir')} /><Ring value={last5.gir} label={t('sg.gir')} /><Ring value={last5.scr} label={t('sg.scr')} /></div>
        <p className="text-center text-sm text-navy/70">{t('sg.classicLine', { p: num(last5.putts18), t: last5.threePutt ?? 0, x: num(last5.pens18) })}</p>
      </Card>
      {clubs.length > 0 && (
        <Card className="space-y-2 p-4">
          <h2 className="font-bold">{t('sg.clubs')}</h2>
          <table className="w-full text-sm tabular-nums">
            <thead><tr className="text-left text-navy/60"><th className="font-semibold">{t('sg.club')}</th><th className="text-right font-semibold">{t('sg.clubAvg')}</th><th className="text-right font-semibold">{t('sg.clubMax')}</th><th className="text-right font-semibold">{t('sg.clubN')}</th></tr></thead>
            <tbody className="divide-y divide-navy/10">{clubs.map((c) => <tr key={c.club}><td className="py-2 font-semibold">{c.club}</td><td className="text-right font-bold">{long(c.avg)} {uLong}</td><td className="text-right">{long(c.max)}</td><td className="text-right">{c.n}</td></tr>)}</tbody>
          </table>
          <p className="text-sm text-navy/60">{t('sg.clubsHint')}</p>
        </Card>
      )}
      <Card className="space-y-2 p-4">
        <h2 className="font-bold">{t('sg.trend')}</h2>
        <p className="text-sm text-navy/60">{t('sg.trendHint')}</p>
        <Trend goal={target(hcp).total} points={list.slice(-12).map((x) => ({ label: formatDate(x.r.played_on, i18n.language), v: x.c.per18.total }))} />
      </Card>
      <Card className="p-4">
        <h2 className="pb-1 font-bold">{t('sg.rounds')}</h2>
        <ul className="divide-y divide-navy/10">
          {[...list].reverse().map(({ r, c }) => (
            <li key={r.id}><button type="button" onClick={() => onOpen(r.id)} className="flex w-full items-center gap-3 py-3 text-left">
              <span className="grid h-11 w-11 shrink-0 place-items-center rounded-full border-2 border-navy font-bold tabular-nums">{c.strokes}</span>
              <span className="min-w-0 flex-1"><span className="block truncate font-semibold">{r.course || t('sg.noCourse')}</span><span className="block text-sm text-navy/60">{[formatDate(r.played_on, i18n.language), t('sg.nHoles', { n: c.played }), t(`sg.kind.${r.kind}`)].join(' · ')}</span></span>
              <b className={cn('tabular-nums', tone(c.per18.total))}>{sgn(c.per18.total)}</b><ChevronRight className="h-5 w-5 text-navy/40" />
            </button></li>
          ))}
        </ul>
      </Card>
      <p className="text-sm text-navy/60">{t('sg.method')}</p>
    </>
  )
}

function Detail({ row: { r, c }, edit, onEdit, onDelete }: { row: Row; edit: boolean; onEdit: () => void; onDelete: () => void }) {
  const { t, i18n } = useTranslation()
  const { sgn, long, short, uLong, uShort } = useNum()
  const [sel, setSel] = useState(() => c.holes.findIndex(Boolean))
  const [ask, setAsk] = useState(false)
  const hole = c.holes[sel]!
  const all = c.holes.flatMap((x, i) => (x?.shots ?? []).map((s) => ({ i, s })))
  type Item = (typeof all)[number]
  const measured = (i: number, n: number) => { const y = shotYards(r.holes[i], n - 1); return [clubOf(r.holes[i], n - 1), y == null ? null : t('sg.flew', { d: `${long(y)} ${uLong}` })].filter(Boolean).map((x) => ` · ${x}`).join('') }
  const say = ({ i, s }: Item) => (s.cat === 'putt' ? t('sg.puttsFrom', { n: s.putts, d: `${short(s.d)} ${uShort}` }) : `${t(`sg.cat.${s.cat}`)} · ${t(`sg.lieShort.${s.lie}`)} ${long(s.d)} ${uLong}${s.pen ? ` · ${t('sg.penShort', { n: s.pen })}` : ''}${measured(i, s.n)}`)
  const pick = (up: boolean) => all.filter(({ s }) => (up ? s.sg > 0.05 : s.sg < -0.05)).sort((a, b) => (up ? b.s.sg - a.s.sg : a.s.sg - b.s.sg)).slice(0, 3)
  const show = (i: number) => { setSel(i); document.getElementById('sg-card')?.scrollIntoView({ block: 'start' }) }
  return (
    <>
      <Card className="space-y-3 bg-navy p-5 text-white">
        <p className="text-sm text-gold">{[formatDate(r.played_on, i18n.language), t(`sg.kind.${r.kind}`), r.tee].filter(Boolean).join(' · ')}</p>
        <h2 className="text-xl font-bold">{r.course || t('sg.noCourse')}</h2>
        <p><span className="text-5xl font-bold tabular-nums">{c.strokes}</span> <span className="text-white/75">{t('sg.roundLine', { par: `${c.toPar > 0 ? '+' : ''}${c.toPar}`, p: c.putts, n: c.played })}</span></p>
        <div className="flex flex-wrap gap-2 text-sm">{(['total', 'tee', 'app', 'short', 'putt'] as const).map((k) => <span key={k} className="rounded-full px-3 py-0.5 ring-1 ring-white/30">{t(`sg.cat.${k}`)} <b>{sgn(c.sg[k])}</b></span>)}</div>
        <p className="text-sm text-white/65">{t('sg.sgNote')}</p>
      </Card>
      <Card id="sg-card" className="scroll-mt-20 space-y-3 p-4">
        <div className="flex items-center justify-between"><h2 className="font-bold">{t('sg.scorecard')}</h2><UnitToggle /></div>
        <Scorecard holes={r.holes} calcs={c.holes} sel={sel} onSelect={setSel} />
        <p className="flex justify-between gap-2"><b>{t('sg.holeN', { n: sel + 1 })} · Par {r.holes[sel].par} · {long(Number(r.holes[sel].len))} {uLong}</b><b className={tone(hole.sg.total)}>{sgn(hole.sg.total)}</b></p>
        <div className="rounded-xl bg-navy/5 p-2"><HoleStrip hole={r.holes[sel]} /></div>
        <ul className="space-y-1 text-sm">{hole.shots.map((s) => <li key={s.n} className="flex justify-between gap-3"><span>{say({ i: sel, s })}</span><b className={cn('tabular-nums', tone(s.sg))}>{sgn(s.sg)}</b></li>)}</ul>
      </Card>
      <Card className="space-y-3 p-4">
        <h2 className="font-bold">{t('sg.highlights')}</h2>
        {[true, false].map((up) => pick(up).length > 0 && (
          <div key={String(up)}><Badge tone={up ? 'good' : 'neutral'}>{t(up ? 'sg.bestShots' : 'sg.costShots')}</Badge>
            <ul className="divide-y divide-navy/10">{pick(up).map((x) => <li key={`${x.i}-${x.s.n}`}><button type="button" className="flex w-full justify-between gap-3 py-2.5 text-left text-sm" onClick={() => show(x.i)}><span>{t('sg.holeN', { n: x.i + 1 })} · {say(x)}</span><b className={cn('tabular-nums', tone(x.s.sg))}>{sgn(x.s.sg)}</b></button></li>)}</ul>
          </div>
        ))}
      </Card>
      {r.note && <Card className="space-y-1 p-4"><h2 className="font-bold">{t('sg.note')}</h2><p className="whitespace-pre-wrap">{r.note}</p></Card>}
      {edit && (
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={onEdit}>{t('sg.editRound')}</Button>
          {ask ? <><Button onClick={onDelete}>{t('sg.deleteYes')}</Button><Button variant="ghost" onClick={() => setAsk(false)}>{t('sg.keep')}</Button></> : <Button variant="ghost" onClick={() => setAsk(true)}>{t('sg.deleteRound')}</Button>}
        </div>
      )}
    </>
  )
}
