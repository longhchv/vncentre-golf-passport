/** So với bạn cùng tuổi trên thế giới (anh Long, 24/12/2026). Mở bằng nút ở màn hình đầu hoặc trong mục Tập luyện. */
import { useState, type ReactNode } from 'react'
import { Link, useParams } from 'react-router'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ChevronLeft, ExternalLink, Play, Star as StarIcon } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Card, td, th } from '@/components/ui/card'
import { Field, FormError, Input } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'
import { UnitToggle } from '@/features/training/UnitToggle'
import { useUnit } from '@/features/training/units'
import { vnToday } from '@/features/training/planner'
import { errorMessage } from '@/lib/db'
import { supabase } from '@/lib/supabase'
import { cn } from '@/lib/utils'
import { starsFor, type Star } from './stars'
import { CourseSteps, FocusCard } from './CourseSteps'
import { ageFrom, clubRow, CLUBS, heightScale, longestDrive, weightScale, type Club, type Reach, type Sex } from './peers'

export interface PeersData {
  name: string; date_of_birth: string | null; birth_year: number | null; gender: string | null
  can_edit: boolean; see_weight: boolean; self_view?: boolean; height_cm: number | null; height_on: string | null; weight_kg: number | null; clubs: Partial<Record<Club, number>>
}
const db = () => supabase!

export function ParentPeersPage() {
  const { studentId = '' } = useParams()
  return <Page key={studentId} studentId={studentId} home="/app" />
}
export function StudentPeersPage() {
  const { studentId } = useAuth()
  const { t } = useTranslation()
  if (!studentId) return <p className="text-navy/60">{t('errors.loadFailed')}</p>
  return <Page studentId={studentId} home="/me" />
}

function Page({ studentId, home }: { studentId: string; home: string }) {
  const { t } = useTranslation()
  const q = useQuery({
    queryKey: ['peers', studentId],
    enabled: Boolean(studentId),
    queryFn: async () => {
      const { data, error } = await db().rpc('peers_get', { p_student_id: studentId })
      if (error) throw error
      return data as PeersData
    },
  })
  return (
    <div className="mx-auto max-w-lg space-y-5">
      <div className="flex items-center justify-between gap-3">
        <Link to={home} className="inline-flex min-h-11 items-center gap-1 text-sm font-semibold text-bronze"><ChevronLeft className="h-4 w-4" aria-hidden /> {t('parent.nav.home')}</Link>
        <UnitToggle />
      </div>
      <h1 className="text-2xl font-bold">{t('peers.title')}</h1>
      {q.isPending ? <p className="text-navy/60">{t('common.loading')}</p>
        : q.isError ? <FormError message={errorMessage(q.error, t)} />
          : <Body data={q.data} studentId={studentId} trainingTo={home === '/me' ? '/me/training' : `/app/training/kid/${studentId}`} />}
    </div>
  )
}

const num = (s: string) => { const n = Number(s.replace(',', '.')); return s.trim() === '' ? null : Number.isFinite(n) ? n : NaN }

function Body({ data, studentId, trainingTo }: { data: PeersData; studentId: string; trainingTo: string }) {
  const { t, i18n } = useTranslation()
  const unit = useUnit()
  const known = data.gender === 'male' || data.gender === 'female' ? data.gender : null
  const [sex, setSex] = useState<Sex>(known ?? 'male')
  const age = ageFrom(data.date_of_birth, data.birth_year, vnToday())
  if (!age) return <Card className="p-4">{t('peers.noAge')}</Card>

  const a = age.decimal
  const cm = data.height_cm == null ? null : Number(data.height_cm)
  const kg = data.weight_kg == null ? null : Number(data.weight_kg)
  const h = heightScale(sex, a, cm)
  const w = data.see_weight ? weightScale(sex, a, cm, kg) : null
  const u = t(`training.unit.${unit}`).toLowerCase()
  const d = (yards: number) => (unit === 'metre' ? Math.round(yards * 0.9144) : yards)
  const n = (x: number) => x.toLocaleString(i18n.language === 'en' ? 'en' : 'vi', { maximumFractionDigits: 1 })
  const mine = data.clubs.dr ?? null
  const drv = clubRow(sex, a, 'dr', mine)
  const best = longestDrive(sex, age.years)
  const stars = starsFor(age.years)

  return (
    <>
      <div>
        <p className="text-lg font-semibold">{data.name}</p>
        <p className="text-navy/70">{age.exact ? t('peers.age', { y: age.years, m: age.months }) : t('peers.ageGuess', { y: age.years })}</p>
        {!known && (
          <div className="flex flex-wrap items-center gap-2 pt-2 text-sm">
            {t('peers.compareWith')}
            {(['male', 'female'] as Sex[]).map((s) => (
              <button key={s} type="button" aria-pressed={sex === s} onClick={() => setSex(s)}
                className={cn('min-h-11 rounded-full border px-4 font-semibold', sex === s ? 'border-navy bg-navy text-white' : 'border-navy/20 bg-white')}>{t(`peers.${s}`)}</button>
            ))}
          </div>
        )}
      </div>

      <FocusCard studentId={studentId} sex={sex} age={a} clubs={data.clubs} trainingTo={trainingTo} />
      {drv && <CourseSteps studentId={studentId} sex={sex} years={age.years} driver={mine} canEdit={data.can_edit} trainingTo={trainingTo} />}

      {h && (
        <Card className="space-y-3 p-4">
          <h2 className="text-lg font-bold">{t('peers.height')}</h2>
          <p className="text-sm text-navy/70">{t('peers.avgHeight', { n: h.marks[2] })}</p>
          <Bar segments={[1, 1, 2, 1, 1]} mid={2} at={h.z == null ? null : (h.z + 3) / 6} label={cm ? t('peers.you', { n: n(cm), u: 'cm' }) : ''}
            ticks={h.marks.map((m, i) => [(i + 1) / 6, String(m)])} />
          {h.band ? (
            <div>
              <p className="font-semibold">{t(`peers.hBand.${h.band}`)}</p>
              <p className="text-sm text-navy/70">{t('peers.taller', { n: h.percent })}. {t('peers.grow')}</p>
            </div>
          ) : <p className="text-sm text-navy/70">{t('peers.needHeight')}</p>}
          {data.see_weight && (
            <div className="space-y-3 border-t border-navy/10 pt-3">
              <h3 className="font-bold">{t('peers.weight')}</h3>
              {w && (
                <>
                  <p className="text-sm text-navy/70">{t('peers.avgWeight', { n: n(w.average) })}</p>
                  <p className="text-sm text-navy/70">{w.guess ? t('peers.wGuess', { a: n(w.low), b: n(w.high) }) : t('peers.wRange', { h: n(cm!), a: n(w.low), b: n(w.high) })}</p>
                  <WeightBar w={w} kg={kg} label={kg ? t('peers.you', { n: n(kg), u: 'kg' }) : ''} n={n} />
                  {w.band && <p className="font-semibold">{t(data.self_view && a < 18 && w.band !== 'ok' ? 'peers.wBand.withParents' : `peers.wBand.${w.band}`)}</p>}
                  <p className="text-sm text-navy/70">{t('peers.doctor')}</p>
                </>
              )}
              {a < 18 && <p className="text-xs text-navy/55">{t('peers.wPrivate')}</p>}
            </div>
          )}
          {data.can_edit && <BodyForm data={data} studentId={studentId} />}
        </Card>
      )}

      {drv ? (
        <>
          <Card className="space-y-3 p-4">
            <h2 className="text-lg font-bold">{t('peers.driver')}</h2>
            <p className="text-sm text-navy/70">{t('peers.avgDriver', { n: d(drv.avg), u })} {t('peers.driverHint')}</p>
            <ol className="space-y-1.5">
              {best && <Step width={100} tone="bg-navy text-white" name={t('peers.best')} range={`${d(best.yards)} ${u}`} />}
              {([
                ['veryLong', 90, t('peers.from', { n: d(drv.veryLong) })],
                ['long', 80, `${d(drv.long)}–${d(drv.veryLong)}`],
                ['average', 70, `${d(drv.from)}–${d(drv.long)}`],
                ['short', 60, t('peers.under', { n: d(drv.from) })],
              ] as [Reach, number, string][]).map(([k, width, range]) => (
                <Step key={k} width={width} tone={drv.reach === k ? 'bg-gold text-navy' : 'bg-navy/10 text-navy'} name={t(`peers.reach.${k}`)} range={`${range} ${u}`}
                  here={drv.reach === k ? `${t('peers.here')}: ${d(mine!)} ${u}` : undefined} />
              ))}
            </ol>
            {mine == null && <p className="text-sm text-navy/70">{t('peers.noDriver')}</p>}
            {drv.reach && drv.reach !== 'veryLong' && (
              <p className="font-semibold">{t('peers.next', { n: d({ short: drv.from, average: drv.long, long: drv.veryLong }[drv.reach]) - d(mine!), u })}</p>
            )}
            {best && <p className="text-xs text-navy/55">{t('peers.bestNote', { a: best.from, b: best.to, y: best.year })}</p>}
          </Card>
          <ClubTable data={data} studentId={studentId} sex={sex} age={a} d={d} u={u} />
        </>
      ) : <Card className="p-4">{t('peers.tooYoung')}</Card>}

      <Card className="space-y-3 p-4">
        <h2 className="flex items-center gap-2 text-lg font-bold"><StarIcon className="h-5 w-5 text-bronze" aria-hidden /> {t('peers.stars', { n: age.years })}</h2>
        {stars.same.length ? stars.same.map((s) => <StarRow key={s.name} s={s} d={d} u={u} />) : <p className="text-sm text-navy/70">{t('peers.starsNone')}</p>}
        <details className="border-t border-navy/10 pt-1">
          <summary className="min-h-11 cursor-pointer py-2 font-semibold text-bronze">{t('peers.starsOther')}</summary>
          <div className="divide-y divide-navy/10">
            {stars.others.map((g) => (
              <details key={g.age}>
                <summary className="min-h-11 cursor-pointer py-2.5 font-semibold">{t('peers.starsGroup', { a: g.age, n: g.list.length })}{g.videos > 0 && <span className="ml-2 text-sm text-bronze">▶ {t('peers.starsVideos', { n: g.videos })}</span>}</summary>
                <div className="space-y-3 pb-3">{g.list.map((s) => <StarRow key={s.name} s={s} d={d} u={u} />)}</div>
              </details>
            ))}
          </div>
        </details>
        <p className="text-xs text-navy/55">{t('peers.starsNote')}</p>
      </Card>

      <details className="text-sm text-navy/70">
        <summary className="min-h-11 cursor-pointer py-2 font-semibold text-navy">{t('peers.sources')}</summary>
        <div className="space-y-2">
          <p>{t('peers.srcBody')} <A href="https://www.who.int/tools/growth-reference-data-for-5to19-years">WHO</A></p>
          <p>{t('peers.srcDriver')} <A href="https://www.drivechipandputt.com/national-finals-records">Drive, Chip and Putt</A></p>
          <p>{t('peers.srcClubs')}</p>
        </div>
      </details>
    </>
  )
}

function StarRow({ s, d, u }: { s: Star; d: (y: number) => number; u: string }) {
  const { t, i18n } = useTranslation()
  const en = i18n.language === 'en'
  return (
    <div className="space-y-1 text-sm">
      <p className="text-base font-semibold">{s.name}, {t('peers.starAge', { n: s.age })}{s.cm ? `, ${t('peers.starTall', { n: s.cm })}` : ''}</p>
      {s.hits?.map((h) => (
        <p key={h.yards}><span className="rounded bg-gold/40 px-1.5 py-0.5 font-bold">{h.club === 'dr' ? 'Driver' : 'Wedge'} {d(h.yards)} {u}</span> {en ? h.en : h.vi}</p>
      ))}
      <p>{en ? s.en : s.vi} <A href={s.url}>{s.source}</A>{s.more && <>{' '}<A href={s.more[0]}>{s.more[1]}</A></>}</p>
      {s.videos && (
        <ul className="space-y-2 pt-1">
          {s.videos.map(([href, vi, enName]) => (
            <li key={href}>
              <a href={href} target="_blank" rel="noopener noreferrer" className="flex min-h-11 items-center gap-2 rounded-xl border border-gold bg-gold/10 px-3 py-2 font-semibold">
                <Play className="h-5 w-5 shrink-0 text-bronze" aria-hidden /> {en ? enName : vi}
              </a>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}

function A({ href, children }: { href: string; children: ReactNode }) {
  return <a href={href} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1 font-semibold text-bronze">{children} <ExternalLink className="h-3.5 w-3.5" aria-hidden /></a>
}

/** Thước ngang: các đoạn theo tỉ lệ, đoạn `mid` là khoảng thường gặp, kim chỉ vị trí của mình (0–1). */
function Bar({ segments, mid, ticks, at, label }: { segments: number[]; mid: number; ticks: [number, string][]; at: number | null; label: string }) {
  const x = at == null ? null : Math.min(0.98, Math.max(0.02, at)) * 100
  return (
    <div className="pt-7">
      <div className="relative">
        {x != null && (
          <>
            <span className="absolute -top-7 whitespace-nowrap rounded bg-navy px-1.5 text-sm font-bold text-white" style={{ left: `${x}%`, transform: `translateX(-${x}%)` }}>{label}</span>
            <span className="absolute -top-1 z-10 h-6 w-1 -translate-x-1/2 rounded bg-navy" style={{ left: `${x}%` }} aria-hidden />
          </>
        )}
        <div className="flex h-4 gap-0.5 overflow-hidden rounded-full" aria-hidden>
          {segments.map((s, i) => <span key={i} style={{ flexGrow: s, flexBasis: 0 }} className={i === mid ? 'bg-gold' : Math.abs(i - mid) === 1 ? 'bg-gold/40' : 'bg-navy/10'} />)}
        </div>
      </div>
      <div className="relative h-5 text-xs text-navy/65">
        {ticks.map(([p, l]) => <span key={p} className="absolute top-1 -translate-x-1/2" style={{ left: `${p * 100}%` }}>{l}</span>)}
      </div>
    </div>
  )
}
function WeightBar({ w, kg, label, n }: { w: NonNullable<ReturnType<typeof weightScale>>; kg: number | null; label: string; n: (x: number) => string }) {
  const lo = w.low * 0.8
  const hi = w.veryHigh * 1.15
  const at = (v: number) => (v - lo) / (hi - lo)
  return <Bar segments={[w.low - lo, w.high - w.low, w.veryHigh - w.high, hi - w.veryHigh]} mid={1} at={kg ? at(kg) : null} label={label} ticks={[w.low, w.high, w.veryHigh].map((v) => [at(v), n(v)])} />
}
function Step({ width, tone, name, range, here }: { width: number; tone: string; name: string; range: string; here?: string }) {
  return (
    <li>
      <div className={cn('flex min-h-10 flex-wrap items-center justify-between gap-x-3 rounded-lg px-3 py-1.5', tone)} style={{ width: `${width}%` }}>
        <span className="font-semibold">{name}</span><span className="text-sm">{range}</span>
      </div>
      {here && <p className="pt-1 text-sm font-bold text-bronze">▲ {here}</p>}
    </li>
  )
}

function useSave(studentId: string) {
  const qc = useQueryClient()
  const { t } = useTranslation()
  const toast = useToast()
  return useMutation({
    mutationFn: async (v: { p_height_cm?: number | null; p_weight_kg?: number | null; p_clubs?: Partial<Record<Club, number>> }) => {
      const { error } = await db().rpc('peers_set', { p_student_id: studentId, ...v })
      if (error) throw error
    },
    onSuccess: async () => { await qc.invalidateQueries({ queryKey: ['peers', studentId] }); toast(t('peers.saved')) },
    onError: (e) => toast(errorMessage(e, t)),
  })
}

function BodyForm({ data, studentId }: { data: PeersData; studentId: string }) {
  const { t } = useTranslation()
  const save = useSave(studentId)
  const [height, setHeight] = useState(data.height_cm == null ? '' : String(Number(data.height_cm)))
  const [weight, setWeight] = useState(data.weight_kg == null ? '' : String(Number(data.weight_kg)))
  const [bad, setBad] = useState(false)
  return (
    <form className="space-y-3 border-t border-navy/10 pt-3" onSubmit={(e) => {
      e.preventDefault()
      const h = num(height)
      const w = data.see_weight ? num(weight) : null
      const wrong = (h != null && !(h >= 80 && h <= 230)) || (w != null && !(w >= 10 && w <= 200))
      setBad(wrong)
      if (!wrong && (h != null || w != null)) save.mutate({ p_height_cm: h, p_weight_kg: w })
    }}>
      <div className="grid grid-cols-2 gap-3">
        <Field label={t('peers.heightCm')}><Input inputMode="decimal" value={height} onChange={(e) => setHeight(e.target.value)} /></Field>
        {data.see_weight && <Field label={t('peers.weightKg')}><Input inputMode="decimal" value={weight} onChange={(e) => setWeight(e.target.value)} /></Field>}
      </div>
      {bad && <FormError message={t('peers.badNumber')} />}
      <Button type="submit" className="w-full" disabled={save.isPending}>{t('peers.save')}</Button>
    </form>
  )
}

const TONE: Record<Reach, string> = { short: 'bg-navy/10 text-navy', average: 'bg-gold/40 text-navy', long: 'bg-emerald-100 text-emerald-900', veryLong: 'bg-emerald-700 text-white' }
function ClubTable({ data, studentId, sex, age, d, u }: { data: PeersData; studentId: string; sex: Sex; age: number; d: (y: number) => number; u: string }) {
  const { t } = useTranslation()
  const unit = useUnit()
  const save = useSave(studentId)
  const [draft, setDraft] = useState<Partial<Record<Club, string>>>({})
  const [bad, setBad] = useState(false)
  const [was, setWas] = useState(unit)
  if (was !== unit) { setWas(unit); setDraft({}) }
  const name = (c: Club) => (c === 'gw' ? t('peers.aw') : c === 'sw' ? t('peers.sw') : c === 'lw' ? t('peers.lw') : t(`training.clubs.code.${c}`))
  const submit = () => {
    const out: Partial<Record<Club, number>> = {}
    let wrong = false
    for (const [c, s] of Object.entries(draft) as [Club, string][]) {
      const v = num(s)
      if (v == null) continue
      const y = Math.round(unit === 'metre' ? v / 0.9144 : v)
      if (!(y >= 1 && y <= 450)) wrong = true
      else if (y !== data.clubs[c]) out[c] = y
    }
    setBad(wrong)
    if (!wrong && Object.keys(out).length) save.mutate({ p_clubs: out }, { onSuccess: () => setDraft({}) })
  }
  return (
    <Card className="space-y-3 p-4">
      <h2 className="text-lg font-bold">{t('peers.clubs')} ({u})</h2>
      <p className="text-sm text-navy/70">{t('peers.clubsHint')}</p>
      <table className="w-full table-fixed text-sm">
        <colgroup><col className="w-[29%]" /><col className="w-[27%]" /><col className="w-[25%]" /><col className="w-[19%]" /></colgroup>
        <thead><tr>{['club', 'mine', 'average', 'far'].map((k) => <th key={k} className={cn(th, 'whitespace-normal px-1.5')}>{t(`peers.${k}`)}</th>)}</tr></thead>
        <tbody>
          {CLUBS.map(([c]) => {
            const y = data.clubs[c]
            const r = clubRow(sex, age, c, y ?? null)!
            return (
              <tr key={c} className="border-t border-navy/10">
                <td className={cn(td, 'px-1.5 font-semibold')}>{name(c)}</td>
                <td className={cn(td, 'px-1.5')}>
                  {data.can_edit
                    ? <Input aria-label={`${t('peers.mine')}: ${name(c)}`} inputMode="numeric" className="px-2 text-center" value={draft[c] ?? (y == null ? '' : String(d(y)))} onChange={(e) => setDraft({ ...draft, [c]: e.target.value })} />
                    : y == null ? '–' : d(y)}
                  {r.reach && <span className={cn('mt-1 block rounded-full px-1 text-center text-xs font-semibold', TONE[r.reach])}>{t(`peers.reach.${r.reach}`)}</span>}
                </td>
                <td className={cn(td, 'px-1.5')}>{d(r.from)}–{d(r.long)}</td>
                <td className={cn(td, 'px-1.5')}>{d(r.long)}</td>
              </tr>
            )
          })}
        </tbody>
      </table>
      {bad && <FormError message={t('peers.badNumber')} />}
      {data.can_edit && <Button type="button" className="w-full" disabled={save.isPending} onClick={submit}>{t('peers.save')}</Button>}
    </Card>
  )
}
