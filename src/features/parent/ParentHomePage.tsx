import { useState } from 'react'
import { Link } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ChevronRight, Gamepad2, Mail, Phone, QrCode, Search } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { supabase } from '@/lib/supabase'
import { Button } from '@/components/ui/button'
import { Badge, Card } from '@/components/ui/card'
import { Mascot } from '@/components/Mascot'
import { useTable } from '@/lib/db'
import { useLocalized } from '@/lib/i18nField'
import type { PassportStage } from '@/lib/types'
import { cn } from '@/lib/utils'
import { visibleEmail } from '@/features/auth/loginLink'
import QRCode from 'qrcode'
import { useGuardianClaims } from '@/features/findchild/ClaimChildrenPage'
import { ModeTiles } from '@/features/compete/ModeTiles'
import { MyGolferHome, useGolferHome } from '@/features/golfer/MyGolferHome'

export interface ChildCardData {
  student_id: string
  full_name: string
  student_code: string | null
  avatar_url: string | null
  link_status: 'active' | 'pending_confirmation'
  relationship: string | null
  can_manage: boolean
  level_number: number | null
  level_name_vi: string | null
  level_name_en: string | null
  group_name_vi: string | null
  group_name_en: string | null
  stage_number: number | null
  stage_name_vi: string | null
  stage_name_en: string | null
  stage_color: string | null
  tier_name_vi: string | null
  tier_name_en: string | null
  school_name: string | null
  grade_class: string | null
  is_event_guest: boolean
  event_name_vi: string | null
  event_name_en: string | null
}

export function useMyChildren() {
  const { session } = useAuth()
  return useQuery({
    queryKey: ['my_children', session?.user.id],
    enabled: Boolean(session),
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('my_children')
      if (error) throw error
      return data as ChildCardData[]
    },
  })
}

/** Thanh 5 giai đoạn Passport, tô màu tới giai đoạn hiện tại (F8). */
export function StageBar({ current }: { current: number | null }) {
  const stages = useTable<PassportStage>('passport_stages', { order: 'number' })
  const loc = useLocalized()
  return (
    <div className="flex gap-1" aria-hidden>
      {stages.data?.map((s) => (
        <span
          key={s.id}
          title={loc(s, 'name')}
          className="h-2 flex-1 rounded-full"
          style={{ background: current && s.number <= current ? s.color : '#08063420' }}
        />
      ))}
    </div>
  )
}

/** Phụ huynh · Trang chủ: thẻ từng con (ảnh, tên, level, giai đoạn, cấp hộ chiếu), nút Thêm con (02 mục 3.2). */
export function ParentHomePage() {
  const { t } = useTranslation()
  const loc = useLocalized()
  const { profile, session } = useAuth()
  const children = useMyChildren()
  const claims = useGuardianClaims(session?.user.id)
  const hasEmail = Boolean(visibleEmail(session?.user.email))
  // Golfer người lớn (giai đoạn 1): có hồ sơ của chính mình → trang "Của tôi"; có cả con → nút chuyển "Của tôi" / "Các con"
  const golfer = useGolferHome(session?.user.id)
  const hasSelf = Boolean(golfer.data?.self)
  const hasKids = golfer.data ? golfer.data.has_children : true
  const [view, setView] = useState<'me' | 'kids'>(() => {
    try {
      return localStorage.getItem('vnc-home-view') === 'kids' ? 'kids' : 'me'
    } catch {
      return 'me'
    }
  })
  const choose = (v: 'me' | 'kids') => {
    setView(v)
    try {
      localStorage.setItem('vnc-home-view', v)
    } catch {
      // bộ nhớ trình duyệt bị chặn: chỉ không nhớ lựa chọn
    }
  }
  const showMe = hasSelf && (view === 'me' || !hasKids)
  // Hồ sơ của chính mình đã có ở "Của tôi": danh sách "Các con" không lặp lại
  const kids = hasSelf ? children.data?.filter((c) => c.relationship !== 'self') : children.data
  const addChild = (
    <Card className="space-y-3 p-4">
      <p className="font-semibold">{t('parent.addChild')}</p>
      <Button asChild size="full">
        <Link to="/activate">
          <QrCode className="h-5 w-5" /> {t('parent.activateAnother')}
        </Link>
      </Button>
      <Button asChild variant="outline" size="full">
        <Link to="/app/find-phone">
          <Phone className="h-5 w-5" /> {t('findPhone.title')}
        </Link>
      </Button>
      <Button asChild variant="outline" size="full">
        <Link to="/app/find">
          <Search className="h-5 w-5" /> {t('parent.noCode')}
        </Link>
      </Button>
    </Card>
  )

  return (
    <div className="mx-auto max-w-lg space-y-5">
      <div className="flex items-center gap-3">
        <Mascot className="h-14 w-14 shrink-0" />
        <div>
          <p className="text-navy/60">{t('parent.hello')}</p>
          <h1 className="text-2xl font-bold">{profile?.full_name}</h1>
        </div>
      </div>

      {(claims.data?.length ?? 0) > 0 && (
        <Card className="flex flex-wrap items-center justify-between gap-3 border-bronze bg-bronze/5 p-4">
          <p className="font-semibold">{t('claimKids.banner', { count: claims.data!.length })}</p>
          <Button asChild size="sm">
            <Link to="/claim-children?next=/app">{t('claimKids.review')}</Link>
          </Button>
        </Card>
      )}

      {!hasEmail && (
        <Card className="flex flex-wrap items-center justify-between gap-3 border-gold bg-gold/10 p-4">
          <p className="flex items-center gap-2 text-brown">
            <Mail className="h-5 w-5 shrink-0" /> {t('parent.addEmailPrompt')}
          </p>
          <Button asChild size="sm" variant="outline">
            <Link to="/account">{t('account.addEmail')}</Link>
          </Button>
        </Card>
      )}

      {hasSelf && hasKids && (
        <div className="grid grid-cols-2 gap-1 rounded-xl bg-navy/5 p-1" role="tablist">
          {(['me', 'kids'] as const).map((v) => (
            <button key={v} type="button" role="tab" aria-selected={view === v} onClick={() => choose(v)}
              className={cn('min-h-11 rounded-lg text-sm font-semibold', view === v ? 'bg-white shadow-sm' : 'text-navy/60')}>
              {t(`golfer.view.${v}`)}
            </button>
          ))}
        </div>
      )}

      {showMe ? (
        <>
          <MyGolferHome home={golfer.data!} />
          {!hasKids && addChild}
        </>
      ) : <>
      {children.isPending || golfer.isPending ? (
        <p className="text-navy/60">{t('common.loading')}</p>
      ) : kids?.length === 0 ? (
        <Card className="space-y-2 p-5 text-center">
          <p className="font-semibold">{t('parent.noChildren')}</p>
          <p className="text-sm text-navy/65">{t('parent.noChildrenHint')}</p>
        </Card>
      ) : (
        <ul className="space-y-3">
          {kids?.map((c) => (
            <li key={c.student_id} className="space-y-3">
              <Link to={`/app/children/${c.student_id}`} className="block">
              <Card className="space-y-3 p-4 hover:border-bronze">
                <div className="flex items-center gap-3">
                  {c.avatar_url ? (
                    <img src={c.avatar_url} alt="" className="h-16 w-16 shrink-0 rounded-full object-cover" />
                  ) : (
                    <span className="flex h-16 w-16 shrink-0 items-center justify-center rounded-full bg-gold/25">
                      <Mascot className="h-12 w-12" />
                    </span>
                  )}
                  <div className="min-w-0 flex-1">
                    <p className="truncate text-lg font-bold">{c.full_name}</p>
                    {c.link_status === 'pending_confirmation' ? (
                      <Badge tone="warn">{t('parent.pendingLink')}</Badge>
                    ) : (
                      <p className="text-sm text-navy/60">
                        {[c.student_code, c.school_name, c.grade_class].filter(Boolean).join(' · ')}
                      </p>
                    )}
                  </div>
                  {c.student_code && c.link_status === 'active' && <KidQr code={c.student_code} />}
                </div>
                {c.is_event_guest ? (
                  <div>
                    <Badge tone="good">{t('parent.eventGuest')}</Badge>
                    <p className="mt-1 text-sm text-navy/70">{loc(c, 'event_name')}</p>
                  </div>
                ) : (<>
                <div className="flex items-end justify-between gap-2">
                  <div>
                    <p className="text-sm text-navy/60">{t('parent.currentLevel')}</p>
                    <p className="text-2xl font-bold">Level {c.level_number ?? 1}</p>
                    {c.link_status === 'active' && <p className="text-sm text-navy/70">{loc(c, 'group_name')}</p>}
                  </div>
                  {c.link_status === 'active' && <Badge>{loc(c, 'tier_name')}</Badge>}
                </div>
                {c.link_status === 'active' && (
                  <div className="space-y-1">
                    <StageBar current={c.stage_number} />
                    <p className="text-sm text-navy/60">
                      {t('parent.stage', { n: c.stage_number })}: {loc(c, 'stage_name')}
                    </p>
                  </div>
                )}
                </>)}
                {c.link_status === 'pending_confirmation' && <p className="text-sm text-navy/65">{t('parent.pendingLinkHint')}</p>}
                <p className="flex items-center justify-end gap-1 text-sm font-semibold text-bronze">
                  {t('parent.openProfile')} <ChevronRight className="h-4 w-4" />
                </p>
              </Card>
              </Link>
              {c.link_status === 'active' && !c.is_event_guest && (
                <ModeTiles studentId={c.student_id} competeTo={`/app/compete/${c.student_id}`} trainingTo={`/app/training/kid/${c.student_id}`} scholarshipTo={`/app/scholarship/${c.student_id}`} />
              )}
            </li>
          ))}
        </ul>
      )}

      {hasKids && (
        <Link to="/noi-game" className="block">
          <Card className="flex items-center gap-3 p-4 hover:border-bronze">
            <Gamepad2 className="h-6 w-6 shrink-0 text-bronze" />
            <span className="min-w-0 flex-1">
              <span className="block font-semibold">{t('gameLink.home')}</span>
              <span className="block text-sm text-navy/65">{t('gameLink.homeHint')}</span>
            </span>
            <ChevronRight className="h-5 w-5 shrink-0 text-navy/40" />
          </Card>
        </Link>
      )}

      {addChild}
      </>}
    </div>
  )
}

/** QR mã VNC của con (spec 34 mục 2.5): chỉ để quét, không dùng để đăng nhập */
function KidQr({ code }: { code: string }) {
  const qr = useQuery({
    queryKey: ['kid-qr', code],
    staleTime: Infinity,
    queryFn: () => QRCode.toDataURL(code, { margin: 1, width: 160 }),
  })
  if (!qr.data) return null
  return <img src={qr.data} alt={code} className="h-16 w-16 shrink-0 rounded-lg bg-white" />
}
