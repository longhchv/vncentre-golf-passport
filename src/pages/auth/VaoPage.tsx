import { useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { FormError } from '@/components/ui/form'
import { Mascot } from '@/components/Mascot'
import { EmailCard } from '@/pages/account/AccountPage'
import { LoginLinkError, redeemLoginLink } from '@/features/auth/loginLink'

type Step = 'start' | 'email' | 'failed'

/**
 * Spec 34 mục 2.3 · /vao/<mã>: đường dẫn đăng nhập BTC/admin gửi qua Zalo.
 * KHÔNG dùng mã khi tải trang (không useEffect, không query): Zalo/Messenger mở trước đường dẫn để làm ô xem trước
 * (bài học PR #56). Chỉ khi phụ huynh bấm "Vào hồ sơ của con" mới gọi máy chủ.
 */
export function VaoPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { token = '' } = useParams()
  const [step, setStep] = useState<Step>('start')
  const [failure, setFailure] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function enter() {
    setBusy(true)
    setFailure(null)
    try {
      const r = await redeemLoginLink(token)
      const { error } = await supabase!.auth.verifyOtp({ token_hash: r.token_hash, type: r.type })
      if (error) throw new LoginLinkError('verify_failed')
      if (r.needs_email) setStep('email')
      else navigate('/login', { replace: true })
    } catch (e) {
      const code = e instanceof LoginLinkError ? e.code : 'network'
      setFailure(code)
      if (code === 'used' || code === 'expired' || code === 'invalid') setStep('failed')
    } finally {
      setBusy(false)
    }
  }

  if (step === 'failed') {
    return (
      <div className="mx-auto max-w-md">
        <Card className="flex flex-col items-center gap-3 p-6 text-center">
          <Mascot className="h-20 w-20" />
          <h1 className="text-xl font-bold">{t('vao.failedTitle')}</h1>
          <p className="text-navy/70">{t(`vao.failed.${failure}`, { defaultValue: t('vao.failed.invalid') })}</p>
          <Button asChild size="full">
            <Link to="/login">{t('vao.loginWithEmail')}</Link>
          </Button>
        </Card>
      </div>
    )
  }

  if (step === 'email') {
    return (
      <div className="mx-auto max-w-md space-y-4">
        <div>
          <h1 className="text-2xl font-bold">{t('vao.addEmailTitle')}</h1>
          <p className="text-navy/70">{t('vao.addEmailBody')}</p>
        </div>
        <EmailCard current={null} verified={false} onVerified={() => navigate('/login', { replace: true })} />
        <Button variant="ghost" size="full" onClick={() => navigate('/login', { replace: true })}>
          {t('vao.later')}
        </Button>
      </div>
    )
  }

  return (
    <div className="mx-auto max-w-md">
      <Card className="flex flex-col items-center gap-3 p-6 text-center">
        <Mascot className="h-20 w-20" />
        <h1 className="text-xl font-bold">{t('vao.title')}</h1>
        <p className="text-navy/70">{t('vao.body')}</p>
        <FormError message={failure ? t('vao.failed.network') : null} />
        <Button size="full" disabled={busy || !token} onClick={() => void enter()}>
          {busy ? t('common.loading') : t('vao.enter')}
        </Button>
        <p className="text-sm text-navy/60">{t('vao.once')}</p>
      </Card>
    </div>
  )
}
