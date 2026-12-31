import { useNavigate, useParams } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ArrowLeft } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/auth/AuthProvider'
import { FullPageSpinner } from '@/auth/RequireWorkspace'
import { Card } from '@/components/ui/card'
import { clubName, pct, rangeDays, type RangeRow } from './rangeHistory'

/** Spec 40 · Lịch sử buổi tập Driving Range của một học viên. Bố mẹ và thầy cô dạy lớp xem được. */
export function RangeHistoryPage() {
  const { studentId = '' } = useParams()
  const { t, i18n } = useTranslation()
  const nav = useNavigate()
  const { session, loading } = useAuth()
  const q = useQuery({
    queryKey: ['game_range_history', studentId],
    enabled: Boolean(session),
    retry: false,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('game_range_history', { p_student_id: studentId })
      if (error) throw error
      return data as { name: string; code: string; rows: RangeRow[] }
    },
  })
  if (loading) return <FullPageSpinner />
  const en = i18n.language === 'en', lang = en ? 'en-GB' : 'vi-VN', tz = 'Asia/Ho_Chi_Minh'
  const date = (d: string) => new Date(`${d}T00:00:00`).toLocaleDateString(lang, { weekday: 'long', day: '2-digit', month: '2-digit', year: 'numeric' })
  const hour = (s: number) => new Date(s * 1000).toLocaleTimeString(lang, { hour: '2-digit', minute: '2-digit', timeZone: tz })
  const days = rangeDays(q.data?.rows ?? [])
  const src = (s: string) => t(`gameLink.rangeSrc.${s}`, { defaultValue: s })

  return (
    <div className="mx-auto max-w-2xl space-y-4 p-4">
      <button type="button" onClick={() => nav(-1)} className="inline-flex min-h-11 items-center gap-1 font-semibold text-bronze"><ArrowLeft className="h-4 w-4" /> {t('gameLink.rangeBack')}</button>
      <h1 className="text-2xl font-bold">{t('gameLink.rangeOpen')}</h1>
      {!session ? (
        <p>{t('gameLink.needLogin')}</p>
      ) : q.isPending ? (
        <p className="text-navy/60">{t('common.loading')}</p>
      ) : q.isError ? (
        <p className="text-red-700">{(q.error as { code?: string }).code === '42501' ? t('gameLink.rangeForbidden') : t('errors.loadFailed')}</p>
      ) : (
        <>
          <p className="font-semibold">{q.data.name} · {q.data.code}{days.length > 0 && ` · ${t('gameLink.rangeTotals', { days: days.length, shots: days.reduce((s, d) => s + d.shots, 0) })}`}</p>
          <p className="text-sm text-navy/70">{t('gameLink.rangeIntro')}</p>
          {days.length === 0 && <Card className="p-5">{t('gameLink.rangeNone')}</Card>}
          {days.map((d) => (
            <Card key={d.day} className="space-y-3 p-4">
              <div>
                <h2 className="text-lg font-bold first-letter:uppercase">{date(d.day)}</h2>
                <p className="text-sm text-navy/70">
                  {[d.from && d.to ? `${hour(d.from)}–${hour(d.to)}` : '', t('gameLink.rangeShots', { n: d.shots }), d.sources.map(src).join(', '), d.devices.join(', ')].filter(Boolean).join(' · ')}
                </p>
              </div>
              {d.aimed > 0 && <Rate label={t('gameLink.rangeDay')} h={d.hits} n={d.aimed} strong />}
              <ul className="space-y-3 border-t border-navy/10 pt-3">
                {d.rows.map((r) => {
                  const sub = [r.tg > 0 ? t('gameLink.rangeTarget', { d: Number(r.tg) }) : `${t('gameLink.rangeNoTarget')} · ${t('gameLink.rangeShots', { n: r.n })}`, r.ca != null ? t('gameLink.rangeCarry', { d: Math.round(r.ca) }) : '', r.b === 'golf' ? '' : t(`gameLink.rangeBall.${r.b}`, { defaultValue: r.b }), d.sources.length > 1 ? src(r.src) : ''].filter(Boolean).join(' · ')
                  return (
                    <li key={[r.src, r.b, r.c, r.tg].join()}>
                      {r.tg > 0 ? <Rate label={clubName(r.c, en)} sub={sub} h={r.h} n={r.n} /> : <><span className="font-semibold">{clubName(r.c, en)}</span><span className="block text-sm text-navy/70">{sub}</span></>}
                    </li>
                  )
                })}
              </ul>
            </Card>
          ))}
        </>
      )}
    </div>
  )
}

function Rate({ label, sub, h, n, strong }: { label: string; sub?: string; h: number; n: number; strong?: boolean }) {
  const { t } = useTranslation()
  return (
    <div>
      <div className="flex items-end justify-between gap-3">
        <div className="min-w-0">
          <span className="font-semibold">{label}</span>
          {sub && <span className="block text-sm text-navy/70">{sub}</span>}
        </div>
        <div className="shrink-0 text-right">
          <span className={strong ? 'text-2xl font-bold' : 'text-lg font-bold'}>{pct(h, n)}%</span>
          <span className="block text-sm text-navy/70">{t('gameLink.rangeIn', { h, n })}</span>
        </div>
      </div>
      <div className="mt-1 h-2 overflow-hidden rounded-full bg-navy/10"><div className="h-full rounded-full bg-bronze" style={{ width: `${pct(h, n)}%` }} /></div>
    </div>
  )
}
