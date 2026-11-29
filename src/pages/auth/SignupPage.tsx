import { useState, type FormEvent } from 'react'
import { Link, useNavigate, useSearchParams } from 'react-router'
import { useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { Button } from '@/components/ui/button'
import { Field, FormError, Input, Select } from '@/components/ui/form'
import { PhoneField } from '@/features/auth/PhoneField'
import { OtpStep } from '@/features/auth/OtpStep'
import { callOtp, otpErrorText, type OtpSent } from '@/features/auth/otp'
import { isVietnamese, toE164 } from '@/features/auth/phone'
import { setLanguage } from '@/i18n'
import { useSetting } from '@/lib/settings'
import { cn } from '@/lib/utils'

type Step = 'phone' | 'otp' | 'profile'
type As = 'parent' | 'player'

/** Vai trò chọn lúc đăng ký: bước Chào mừng đọc lại để chọn sẵn "Người chơi / phụ huynh". */
export const SIGNUP_AS_KEY = 'gp-signup-as'

/**
 * F1 · Đăng ký phụ huynh hoặc người chơi (golfer người lớn — cùng một loại tài khoản, chỉ khác lời hướng dẫn):
 * SĐT → OTP → mật khẩu + họ tên + email.
 * Kênh mã: số nước ngoài → email; số VN → theo công tắc `auth.otp_vn_channel` (spec 16): 'email' (mặc định) đi như
 * số nước ngoài (bắt buộc email, SĐT lưu chưa xác minh), 'zalo' → Zalo, lỗi thì SMS (email tuỳ chọn ở bước 3).
 */
export function SignupPage() {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const qc = useQueryClient()
  const [params] = useSearchParams()
  const next = params.get('next') || '/app'
  const [as, setAs] = useState<As>(params.get('as') === 'player' ? 'player' : 'parent')
  const p = as === 'player' ? 'player' : 'parent'

  const [step, setStep] = useState<Step>('phone')
  const [dial, setDial] = useState('84')
  const [local, setLocal] = useState('')
  const [email, setEmail] = useState('')
  const [sent, setSent] = useState<OtpSent | null>(null)
  const [ticket, setTicket] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const vnChannel = useSetting<string>('auth.otp_vn_channel', 'email').value
  const phone = toE164(dial, local)
  const foreign = phone ? !isVietnamese(phone) : dial !== '84'
  // Mã gửi qua email: bắt buộc nhập email ở bước 1
  const viaEmail = foreign || vnChannel !== 'zalo'

  async function send() {
    const r = await callOtp<OtpSent>({ action: 'send', purpose: 'signup', phone, email: viaEmail ? email : undefined, lang: i18n.language })
    setSent(r)
    setStep('otp')
  }

  async function onPhone(e: FormEvent) {
    e.preventDefault()
    if (!phone) return setError(t('auth.invalidPhone'))
    setBusy(true)
    setError(null)
    try {
      await send()
    } catch (err) {
      setError(otpErrorText(t, err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="mx-auto max-w-md space-y-5">
      <div className="space-y-1">
        <h1 className="text-2xl font-bold">{t(as === 'player' ? 'signup.titlePlayer' : 'signup.title')}</h1>
        <p className="text-sm text-navy/60">{t('signup.stepOf', { n: step === 'phone' ? 1 : step === 'otp' ? 2 : 3 })}</p>
      </div>
      {step === 'phone' && (
        <div className="space-y-1">
          <p className="text-sm font-semibold">{t('signup.as')}</p>
          <div role="radiogroup" className="grid grid-cols-2 gap-1 rounded-xl bg-navy/5 p-1">
            {(['parent', 'player'] as const).map((k) => (
              <button
                key={k}
                type="button"
                role="radio"
                aria-checked={as === k}
                onClick={() => setAs(k)}
                className={cn('min-h-11 rounded-lg px-2 text-sm font-semibold', as === k ? 'bg-white shadow-sm' : 'text-navy/60')}
              >
                {t(k === 'player' ? 'signup.asPlayer' : 'signup.asParent')}
              </button>
            ))}
          </div>
        </div>
      )}
      {step !== 'otp' && (
        <p className="rounded-xl bg-navy/5 p-3 text-sm text-navy/80">{t(as === 'player' ? 'signup.accountIntroPlayer' : 'signup.accountIntro')}</p>
      )}

      {step === 'phone' && (
        <form onSubmit={onPhone} className="space-y-4">
          <PhoneField dial={dial} onDial={setDial} value={local} onChange={setLocal} label={t(`signup.${p}Phone`)} />
          {viaEmail && (
            <Field label={t(`signup.${p}Email`) + ' *'} hint={t(foreign ? 'signup.foreignEmailHint' : 'signup.vnEmailHint')}>
              <Input type="email" required autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />
            </Field>
          )}
          <FormError message={error} />
          <Button type="submit" size="full" disabled={busy || !local.trim()}>
            {busy ? t('common.loading') : t('signup.sendCode')}
          </Button>
          <p className="text-center text-sm">
            {t('signup.haveAccount')}{' '}
            <Link to={`/login?tab=${as}${params.get('next') ? `&next=${encodeURIComponent(next)}` : ''}`} className="font-semibold text-bronze">
              {t('common.login')}
            </Link>
          </p>
        </form>
      )}

      {step === 'otp' && sent && (
        <OtpStep
          sent={sent}
          onBack={() => setStep('phone')}
          onResend={send}
          onVerified={(tk) => {
            setTicket(tk)
            setStep('profile')
          }}
        />
      )}

      {step === 'profile' && (
        <ProfileStep
          as={as}
          viaEmail={viaEmail}
          verifiedEmail={email}
          ticket={ticket}
          onDone={async (login, password, lang) => {
            const { error: e } = await supabase!.auth.signInWithPassword({ ...login, password })
            if (e) throw e
            try {
              localStorage.setItem(SIGNUP_AS_KEY, as)
            } catch { /* trình duyệt chặn bộ nhớ: bước Chào mừng không chọn sẵn */ }
            await setLanguage(lang)
            qc.invalidateQueries({ queryKey: ['account'] })
            navigate(next, { replace: true })
          }}
        />
      )}
    </div>
  )
}

function ProfileStep({
  as,
  viaEmail,
  verifiedEmail,
  ticket,
  onDone,
}: {
  as: As
  viaEmail: boolean
  verifiedEmail: string
  ticket: string
  onDone: (login: { phone: string } | { email: string }, password: string, lang: 'vi' | 'en') => Promise<void>
}) {
  const { t, i18n } = useTranslation()
  const p = as === 'player' ? 'player' : 'parent'
  const [fullName, setFullName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [lang, setLang] = useState<'vi' | 'en'>(i18n.language === 'en' ? 'en' : 'vi')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (password !== confirm) return setError(t('auth.passwordMismatch'))
    setBusy(true)
    setError(null)
    try {
      const r = await callOtp<{ login: { phone: string } | { email: string } }>({
        action: 'complete',
        ticket,
        full_name: fullName,
        email: viaEmail ? undefined : email.trim() || undefined,
        password,
        lang,
      })
      await onDone(r.login, password, lang)
    } catch (err) {
      setError(otpErrorText(t, err))
      setBusy(false)
    }
  }

  return (
    <form onSubmit={submit} className="space-y-4">
      <Field label={t(`signup.${p}Name`) + ' *'} hint={t(`signup.${p}NameHint`)}>
        <Input required autoComplete="name" value={fullName} onChange={(e) => setFullName(e.target.value)} />
      </Field>
      {viaEmail ? (
        <p className="text-sm text-navy/70">{t('signup.emailVerified', { email: verifiedEmail })}</p>
      ) : (
        <Field label={t(`signup.${p}Email`)} hint={t('signup.emailOptional')}>
          <Input type="email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />
        </Field>
      )}
      <Field label={t('auth.password') + ' *'} hint={t(viaEmail ? 'signup.passwordHintEmail' : 'signup.passwordHint')}>
        <Input type="password" required autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} />
      </Field>
      <Field label={t('auth.confirmPassword') + ' *'}>
        <Input type="password" required autoComplete="new-password" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
      </Field>
      <Field label={t('signup.language')}>
        <Select value={lang} onChange={(e) => setLang(e.target.value as 'vi' | 'en')}>
          <option value="vi">Tiếng Việt</option>
          <option value="en">English</option>
        </Select>
      </Field>
      <FormError message={error} />
      <Button type="submit" size="full" disabled={busy}>
        {busy ? t('common.loading') : t('signup.finish')}
      </Button>
    </form>
  )
}
