import { Link } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ChevronRight, Dumbbell, ExternalLink, Hash, Trophy } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { Badge, Card } from '@/components/ui/card'
import { Mascot } from '@/components/Mascot'
import { ModeTiles } from '@/features/compete/ModeTiles'
import { useTrainingSettings } from '@/features/training/api'
import { vnToday } from '@/features/training/planner'
import { formatDate, useLocalized } from '@/lib/i18nField'

// Golfer người lớn — giai đoạn 1 (anh Long, 29/11/2026): trang "Của tôi" cho tài khoản có hồ sơ golfer của chính mình
// (quan hệ self): mã VNC, handicap hiện tại và các vòng gần đây từ app Handicap (hdcp.vncentre.net, dùng chung máy chủ).

export interface GolferHome {
  self: { student_id: string; full_name: string; student_code: string; avatar_url: string | null; birth_year: number | null } | null
  handicap: { handicap_index: number | null; holes_posted: number; scores_posted: number; min_holes_required: number | null; updated_at: string | null } | null
  member: { federation_id: string; status: string; club: string | null } | null
  rounds: { id: string; played_on: string; course: string | null; holes: '18' | 'F' | 'B'; type: string; status: string; gross: number | null }[]
  has_children: boolean
  /** Giai đoạn 2 */
  training: {
    enabled: boolean
    level: { number: number; name_vi: string; name_en: string } | null
    goal: {
      program_vi: string
      program_en: string
      hcp_start: number | null
      hcp_target: number
      months: number
      start_date: string
      week: number
      day: number
      weeks: number
      days_per_week: number
      progress: number
    } | null
    sessions: number
    minutes: number
    sessions_30d: number
    recent: { practiced_on: string; done_minutes: number; planned_minutes: number; note: string | null }[]
    cards_passed: number
    cards_recent: { title_vi: string; title_en: string | null; on: string }[]
  } | null
  /** Giai đoạn 3 */
  competition: {
    results: {
      series_vi: string
      series_en: string
      season: string
      stage_no: number
      played_on: string
      venue: string | null
      kind: 'student' | 'parent' | 'teacher'
      group: string | null
      to_par: number | null
      title_vi: string | null
      title_en: string | null
      culture_vi: string | null
      culture_en: string | null
      points: number
    }[]
    standing: { season: string; season_vi: string; season_en: string; total_points: number; rank: number; tied: boolean; players: number } | null
    whs_competition_rounds: number
  } | null
}

const HANDICAP_APP = 'https://hdcp.vncentre.net'

/** Dữ liệu trang "Của tôi". Máy chủ chưa có hàm (chưa chạy migration) → null: trang chủ giữ giao diện cũ. */
export function useGolferHome(userId: string | undefined) {
  return useQuery({
    queryKey: ['golfer-home', userId],
    enabled: Boolean(userId),
    staleTime: 60_000,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('my_golfer_home')
      if (error) return null
      return data as GolferHome
    },
  })
}

export function MyGolferHome({ home }: { home: GolferHome }) {
  const { t, i18n } = useTranslation()
  const me = home.self!
  const hi = home.handicap?.handicap_index
  // Các bạn nhỏ tự đứng tên tài khoản: mở phần tập theo level, không mở giáo án người lớn
  const { minAge } = useTrainingSettings()
  const junior = me.birth_year != null && Number(vnToday().slice(0, 4)) - me.birth_year < minAge
  const trainingTo = junior ? `/app/training/kid/${me.student_id}` : '/app/training'
  return (
    <div className="space-y-4">
      <Card className="space-y-3 p-4">
        <div className="flex items-center gap-3">
          {me.avatar_url ? (
            <img src={me.avatar_url} alt="" className="h-16 w-16 shrink-0 rounded-full object-cover" />
          ) : (
            <span className="flex h-16 w-16 shrink-0 items-center justify-center rounded-full bg-gold/25">
              <Mascot className="h-12 w-12" />
            </span>
          )}
          <div className="min-w-0 flex-1">
            <p className="truncate text-lg font-bold">{me.full_name}</p>
            <Link to="/vnc" className="inline-flex items-center gap-1 font-mono text-lg font-bold tracking-wider text-bronze">
              <Hash className="h-4 w-4" /> {me.student_code}
            </Link>
          </div>
        </div>
        <div className="grid grid-cols-2 gap-3">
          <div className="rounded-2xl bg-navy p-3 text-center text-white">
            <p className="text-sm text-white/70">{t('golfer.hi')}</p>
            <p className="text-4xl font-extrabold tabular-nums">{hi != null ? hi.toFixed(1) : '—'}</p>
            {home.handicap?.updated_at && <p className="text-xs text-white/60">{formatDate(home.handicap.updated_at, i18n.language)}</p>}
          </div>
          <div className="rounded-2xl bg-gold/20 p-3 text-center">
            <p className="text-sm text-navy/70">{t('golfer.rounds')}</p>
            <p className="text-4xl font-extrabold tabular-nums">{home.handicap?.scores_posted ?? 0}</p>
            {home.member?.club && <p className="truncate text-xs text-navy/60">{home.member.club}</p>}
          </div>
        </div>
        {hi == null && (
          <p className="text-sm text-navy/65">
            {home.member
              ? t('golfer.hiPending', { holes: home.handicap?.holes_posted ?? 0, min: home.handicap?.min_holes_required ?? 54 })
              : t('golfer.noMember')}
          </p>
        )}
        <a href={HANDICAP_APP} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 text-sm font-semibold text-bronze">
          <ExternalLink className="h-4 w-4" /> {home.member ? t('golfer.openHandicap') : t('golfer.joinHandicap')}
        </a>
      </Card>

      <ModeTiles studentId={me.student_id} competeTo={`/app/compete/${me.student_id}`} trainingTo={trainingTo} scholarshipTo={`/app/scholarship/${me.student_id}`} adult={!junior} />

      <Card className="space-y-2 p-4">
        <h2 className="font-bold">{t('golfer.recent')}</h2>
        {home.rounds.length === 0 ? (
          <p className="text-sm text-navy/60">{t('golfer.noRounds')}</p>
        ) : (
          <ul className="divide-y divide-navy/10">
            {home.rounds.map((r) => (
              <li key={r.id} className="flex items-center justify-between gap-3 py-2">
                <div className="min-w-0">
                  <p className="truncate font-semibold">{r.course ?? '—'}</p>
                  <p className="text-sm text-navy/60">
                    {formatDate(r.played_on, i18n.language)} · {t(`golfer.holes.${r.holes}`)}
                    {r.type === 'competition' ? ` · ${t('golfer.competitionRound')}` : ''}
                  </p>
                </div>
                <div className="shrink-0 text-right">
                  <p className="text-2xl font-bold tabular-nums">{r.gross ?? '—'}</p>
                  <Badge tone={r.status === 'attested' ? 'good' : r.status === 'disputed' ? 'bad' : 'warn'}>{t(`golfer.status.${r.status}`)}</Badge>
                </div>
              </li>
            ))}
          </ul>
        )}
      </Card>

      {home.training && <TrainingCard t={home.training} to={trainingTo} />}
      {home.competition && <CompetitionCard c={home.competition} />}

      <Link to={`/app/children/${me.student_id}`}>
        <Card className="flex items-center justify-between gap-2 p-4 hover:bg-navy/5">
          <span className="font-bold">{t('golfer.fullProfile')}</span>
          <ChevronRight className="h-5 w-5 text-navy/40" />
        </Card>
      </Link>
    </div>
  )
}

/** Giai đoạn 2 · Tập luyện của chính mình: level, mục tiêu và tiến độ giáo án, số buổi, buổi gần đây, thẻ thử thách. */
function TrainingCard({ t: tr, to }: { t: NonNullable<GolferHome['training']>; to: string }) {
  const { t, i18n } = useTranslation()
  const loc = useLocalized()
  const hasData = tr.goal || tr.sessions > 0 || tr.cards_passed > 0
  if (!hasData && !tr.enabled) return null
  return (
    <Card className="space-y-3 p-4">
      <h2 className="flex items-center gap-2 font-bold"><Dumbbell className="h-5 w-5 text-bronze" /> {t('golfer.training.title')}</h2>
      {tr.level && (
        <p className="text-sm text-navy/70">
          {t('golfer.training.level', { n: tr.level.number })} · {loc({ name_vi: tr.level.name_vi, name_en: tr.level.name_en }, 'name')}
        </p>
      )}
      {tr.goal ? (
        <div className="space-y-1 rounded-2xl bg-navy/5 p-3">
          <p className="font-semibold">{loc({ name_vi: tr.goal.program_vi, name_en: tr.goal.program_en }, 'name')}</p>
          <p className="text-sm text-navy/70">
            {t('golfer.training.target', { from: tr.goal.hcp_start ?? '—', to: tr.goal.hcp_target, months: tr.goal.months })}
          </p>
          <div className="h-2 overflow-hidden rounded-full bg-navy/10">
            <div className="h-full rounded-full bg-bronze" style={{ width: `${tr.goal.progress ?? 0}%` }} />
          </div>
          <p className="text-xs text-navy/60">{t('golfer.training.cursor', { week: tr.goal.week, weeks: tr.goal.weeks, pct: tr.goal.progress ?? 0 })}</p>
        </div>
      ) : (
        <p className="text-sm text-navy/60">{t('golfer.training.noGoal')}</p>
      )}
      <div className="grid grid-cols-3 gap-2 text-center">
        {[
          [tr.sessions, t('golfer.training.sessions')],
          [tr.minutes, t('golfer.training.minutes')],
          [tr.cards_passed, t('golfer.training.cards')],
        ].map(([n, label]) => (
          <div key={String(label)} className="rounded-xl bg-gold/15 py-2">
            <p className="text-2xl font-extrabold tabular-nums">{n}</p>
            <p className="text-xs text-navy/60">{label}</p>
          </div>
        ))}
      </div>
      {tr.recent.length > 0 && (
        <ul className="divide-y divide-navy/10 text-sm">
          {tr.recent.map((r, i) => (
            <li key={i} className="flex justify-between gap-2 py-1.5">
              <span>{formatDate(r.practiced_on, i18n.language)}{r.note ? ` · ${r.note}` : ''}</span>
              <span className="tabular-nums text-navy/70">{t('golfer.training.done', { done: Math.round(r.done_minutes), planned: r.planned_minutes })}</span>
            </li>
          ))}
        </ul>
      )}
      {tr.cards_recent.length > 0 && (
        <p className="text-sm text-navy/70">
          {t('golfer.training.recentCards')}: {tr.cards_recent.map((c) => loc({ name_vi: c.title_vi, name_en: c.title_en ?? c.title_vi }, 'name')).join(', ')}
        </p>
      )}
      {tr.enabled && (
        <Link to={to} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze">
          {t('golfer.training.open')} <ChevronRight className="h-4 w-4" />
        </Link>
      )}
    </Card>
  )
}

/** Giai đoạn 3 · Thi đấu: thứ hạng mùa, các giải đã đi, kết quả, điểm. */
function CompetitionCard({ c }: { c: NonNullable<GolferHome['competition']> }) {
  const { t, i18n } = useTranslation()
  const loc = useLocalized()
  return (
    <Card className="space-y-3 p-4">
      <h2 className="flex items-center gap-2 font-bold"><Trophy className="h-5 w-5 text-bronze" /> {t('golfer.competition.title')}</h2>
      {c.standing && (
        <div className="grid grid-cols-2 gap-2 text-center">
          <div className="rounded-xl bg-navy p-2 text-white">
            <p className="text-xs text-white/70">{loc({ name_vi: c.standing.season_vi, name_en: c.standing.season_en }, 'name')}</p>
            <p className="text-2xl font-extrabold">
              {c.standing.tied ? 'T' : ''}{c.standing.rank}<span className="text-sm font-semibold text-white/70"> / {c.standing.players}</span>
            </p>
          </div>
          <div className="rounded-xl bg-gold/20 p-2">
            <p className="text-xs text-navy/70">{t('golfer.competition.seasonPoints')}</p>
            <p className="text-2xl font-extrabold tabular-nums">{c.standing.total_points}</p>
          </div>
        </div>
      )}
      {c.results.length === 0 ? (
        <p className="text-sm text-navy/60">{t('golfer.competition.none')}</p>
      ) : (
        <ul className="divide-y divide-navy/10">
          {c.results.map((r, i) => (
            <li key={i} className="flex items-start justify-between gap-3 py-2">
              <div className="min-w-0">
                <p className="font-semibold">
                  {loc({ name_vi: r.series_vi, name_en: r.series_en }, 'name')} · {t('golfer.competition.stage', { n: r.stage_no })}
                </p>
                <p className="text-sm text-navy/60">
                  {[formatDate(r.played_on, i18n.language), r.venue, r.group || (r.kind !== 'student' ? t(`golfer.competition.kind.${r.kind}`) : null)]
                    .filter(Boolean)
                    .join(' · ')}
                </p>
                <p className="text-sm">
                  {[r.title_vi && loc({ name_vi: r.title_vi, name_en: r.title_en ?? r.title_vi }, 'name'),
                    r.culture_vi && loc({ name_vi: r.culture_vi, name_en: r.culture_en ?? r.culture_vi }, 'name'),
                    r.to_par != null ? t('golfer.competition.toPar', { n: r.to_par > 0 ? `+${r.to_par}` : r.to_par }) : null]
                    .filter(Boolean)
                    .join(' · ')}
                </p>
              </div>
              <p className="shrink-0 text-xl font-bold text-bronze tabular-nums">{r.points}</p>
            </li>
          ))}
        </ul>
      )}
      {c.whs_competition_rounds > 0 && (
        <p className="text-sm text-navy/60">{t('golfer.competition.whs', { n: c.whs_competition_rounds })}</p>
      )}
    </Card>
  )
}
