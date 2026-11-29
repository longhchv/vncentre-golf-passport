import { Link } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ChevronRight, ExternalLink, Hash } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { Badge, Card } from '@/components/ui/card'
import { Mascot } from '@/components/Mascot'
import { formatDate } from '@/lib/i18nField'

// Golfer người lớn — giai đoạn 1 (anh Long, 29/11/2026): trang "Của tôi" cho tài khoản có hồ sơ golfer của chính mình
// (quan hệ self): mã VNC, handicap hiện tại và các vòng gần đây từ app Handicap (hdcp.vncentre.net, dùng chung máy chủ).

export interface GolferHome {
  self: { student_id: string; full_name: string; student_code: string; avatar_url: string | null; birth_year: number | null } | null
  handicap: { handicap_index: number | null; holes_posted: number; scores_posted: number; min_holes_required: number | null; updated_at: string | null } | null
  member: { federation_id: string; status: string; club: string | null } | null
  rounds: { id: string; played_on: string; course: string | null; holes: '18' | 'F' | 'B'; type: string; status: string; gross: number | null }[]
  has_children: boolean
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
                    {r.type === 'competition' ? ` · ${t('golfer.competition')}` : ''}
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

      <Link to={`/app/children/${me.student_id}`}>
        <Card className="flex items-center justify-between gap-2 p-4 hover:bg-navy/5">
          <span className="font-bold">{t('golfer.fullProfile')}</span>
          <ChevronRight className="h-5 w-5 text-navy/40" />
        </Card>
      </Link>
    </div>
  )
}
