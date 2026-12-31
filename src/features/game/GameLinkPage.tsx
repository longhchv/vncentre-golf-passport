import { useState } from 'react'
import { Link, useSearchParams } from 'react-router'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { CheckCircle2, Gamepad2, Smartphone } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { errorMessage } from '@/lib/db'
import { cn } from '@/lib/utils'
import { useAuth } from '@/auth/AuthProvider'
import { FullPageSpinner } from '@/auth/RequireWorkspace'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { formatGameCode, gameCode, type GameSummary } from './gameCode'

interface Person {
  student_id: string
  full_name: string
  student_code: string
  grade_class: string | null
  summary: GameSummary
  devices: { id: string; label: string; created_at: string; last_seen_at: string }[]
}

/** Spec 40 · /noi-game?ma=ABCD2345: bố mẹ chọn con và đồng ý nối máy đang chơi game với mã VNC. */
export function GameLinkPage() {
  const { t, i18n } = useTranslation()
  const { session, loading } = useAuth()
  const [params, setParams] = useSearchParams()
  const qc = useQueryClient()
  const ma = gameCode(params.get('ma') ?? '')
  const [typed, setTyped] = useState('')
  const [who, setWho] = useState<string | null>(null)
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const info = useQuery({
    queryKey: ['game_link_info', ma, session?.user.id],
    enabled: Boolean(session) && ma.length === 8 && !done,
    queryFn: async () => {
      const { data, error: e } = await supabase!.rpc('game_link_info', { p_code: ma })
      if (e) throw e
      return data as { status: 'ok' | 'not_found' | 'expired' | 'used'; label?: string }
    },
  })
  const people = useQuery({
    queryKey: ['game_my_people', session?.user.id],
    enabled: Boolean(session),
    queryFn: async () => {
      const { data, error: e } = await supabase!.rpc('game_my_people')
      if (e) throw e
      return data as Person[]
    },
  })
  const approve = useMutation({
    mutationFn: async (studentId: string) => {
      const { data, error: e } = await supabase!.rpc('game_link_approve', { p_code: ma, p_student_id: studentId })
      if (e) throw e
      return data as { ok?: boolean; error?: string }
    },
    onSuccess: (r) => {
      if (r.error) return setError(t(`gameLink.err.${r.error}`))
      setError(null)
      setDone(true)
      // Máy chơi nhận khoá sau vài giây rồi mới hiện trong danh sách
      setTimeout(() => void qc.invalidateQueries({ queryKey: ['game_my_people'] }), 8000)
    },
    onError: (e: Error) => setError(errorMessage(e, t)),
  })
  const revoke = useMutation({
    mutationFn: async (id: string) => {
      const { error: e } = await supabase!.rpc('game_device_revoke', { p_device_id: id })
      if (e) throw e
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['game_my_people'] }),
    onError: (e: Error) => setError(errorMessage(e, t)),
  })

  if (loading) return <FullPageSpinner />
  const here = `/noi-game${ma ? `?ma=${ma}` : ''}`
  const picked = who ?? (people.data?.length === 1 ? people.data[0].student_id : null)
  const date = (s: string) => new Date(s).toLocaleDateString(i18n.language === 'en' ? 'en-GB' : 'vi-VN')

  return (
    <div className="mx-auto max-w-lg space-y-5">
      <div className="space-y-2">
        <h1 className="flex items-center gap-2 text-2xl font-bold"><Gamepad2 className="h-7 w-7 text-bronze" /> {t('gameLink.title')}</h1>
        <p className="text-navy/70">{t('gameLink.intro')}</p>
      </div>

      {!session ? (
        <Card className="space-y-3 p-5">
          <p>{t('gameLink.needLogin')}</p>
          <Button asChild size="full"><Link to={`/login?next=${encodeURIComponent(here)}`}>{t('common.login')}</Link></Button>
        </Card>
      ) : done ? (
        <Card className="space-y-3 p-5 text-center">
          <CheckCircle2 className="mx-auto h-12 w-12 text-green-700" />
          <p className="text-lg font-semibold">{t('gameLink.approved')}</p>
          <Button variant="outline" onClick={() => { setDone(false); setWho(null); setTyped(''); setParams({}) }}>{t('gameLink.another')}</Button>
        </Card>
      ) : ma.length !== 8 || (info.data && info.data.status !== 'ok') || info.isError ? (
        <Card className="space-y-3 p-5">
          {info.data && info.data.status !== 'ok' && <p className="text-red-700">{t(`gameLink.err.${info.data.status}`)}</p>}
          {info.isError && <p className="text-red-700">{t('errors.loadFailed')}</p>}
          <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); if (gameCode(typed).length === 8) setParams({ ma: gameCode(typed) }) }}>
            <label className="block space-y-1">
              <span className="font-semibold">{t('gameLink.codeLabel')}</span>
              <input
                value={typed}
                onChange={(e) => setTyped(formatGameCode(e.target.value))}
                placeholder="ABCD-2345"
                autoCapitalize="characters"
                autoComplete="off"
                spellCheck={false}
                className="h-14 w-full rounded-xl border border-navy/20 bg-white px-4 text-center text-2xl font-bold tracking-widest"
              />
            </label>
            <p className="text-sm text-navy/60">{t('gameLink.codeHint')}</p>
            <Button type="submit" size="full" disabled={gameCode(typed).length !== 8}>{t('gameLink.check')}</Button>
          </form>
        </Card>
      ) : info.isPending || people.isPending ? (
        <p className="text-navy/60">{t('common.loading')}</p>
      ) : (
        <Card className="space-y-4 p-5">
          <p className="flex items-center gap-2 font-semibold">
            <Smartphone className="h-5 w-5 shrink-0 text-bronze" />
            {info.data?.label ? t('gameLink.device', { name: info.data.label }) : t('gameLink.deviceNoName')}
          </p>
          {people.data?.length ? (
            <>
              <fieldset className="space-y-2">
                <legend className="mb-2 font-semibold">{t('gameLink.chooseWho')}</legend>
                {people.data.map((p) => (
                  <label key={p.student_id} className={cn('flex min-h-14 cursor-pointer items-center gap-3 rounded-xl border px-4 py-2', picked === p.student_id ? 'border-bronze bg-gold/20' : 'border-navy/15')}>
                    <input type="radio" name="who" className="h-5 w-5" checked={picked === p.student_id} onChange={() => setWho(p.student_id)} />
                    <span className="min-w-0">
                      <span className="block font-semibold">{p.full_name}</span>
                      <span className="block text-sm text-navy/60">{[p.student_code, p.grade_class].filter(Boolean).join(' · ')}</span>
                    </span>
                  </label>
                ))}
              </fieldset>
              <p className="text-sm text-navy/70">{t('gameLink.consent')}</p>
              <Button size="full" disabled={!picked || approve.isPending} onClick={() => picked && approve.mutate(picked)}>{t('gameLink.approve')}</Button>
            </>
          ) : (
            <p>{t('gameLink.noPeople')}</p>
          )}
        </Card>
      )}
      {error && <p className="text-red-700">{error}</p>}

      {session && Boolean(people.data?.length) && (
        <section className="space-y-3">
          <h2 className="text-lg font-bold">{t('gameLink.connected')}</h2>
          {people.data!.map((p) => (
            <Card key={p.student_id} className="space-y-2 p-4">
              <p className="font-semibold">{p.full_name}</p>
              {p.summary.level != null && <p className="text-sm">{t('gameLink.gameLevel', { level: p.summary.level, title: p.summary.title })}</p>}
              <p className="text-sm text-navy/70">
                {p.summary.last_day ? t('gameLink.week', { days: p.summary.days7, shots: p.summary.shots7, hits: p.summary.hits7, correct: p.summary.correct7, answers: p.summary.answers7 }) : t('gameLink.noPlay')}
              </p>
              <Link to={`/noi-game/buoi-tap/${p.student_id}`} className="inline-flex min-h-11 items-center font-semibold text-bronze">{t('gameLink.rangeOpen')}</Link>
              {p.devices.length === 0 && <p className="text-sm text-navy/60">{t('gameLink.none')}</p>}
              {p.devices.map((d) => (
                <div key={d.id} className="flex items-center justify-between gap-3 border-t border-navy/10 pt-2">
                  <div className="min-w-0">
                    <p className="truncate">{d.label || t('gameLink.noDeviceName')}</p>
                    <p className="text-sm text-navy/60">{t('gameLink.lastSeen', { date: date(d.last_seen_at) })}</p>
                  </div>
                  <Button variant="outline" disabled={revoke.isPending} onClick={() => window.confirm(t('gameLink.unlinkConfirm')) && revoke.mutate(d.id)}>{t('gameLink.unlink')}</Button>
                </div>
              ))}
            </Card>
          ))}
        </section>
      )}
    </div>
  )
}
