import { useMemo, useState, type FormEvent } from 'react'
import { Link } from 'react-router'
import { useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { PartyPopper, Smartphone } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { supabase } from '@/lib/supabase'
import { useSetting } from '@/lib/settings'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Checkbox, Field, FormError, Input, Select } from '@/components/ui/form'
import { Mascot } from '@/components/Mascot'
import { PhoneField } from '@/features/auth/PhoneField'
import { OtpStep } from '@/features/auth/OtpStep'
import { callOtp, otpErrorText, type OtpSent } from '@/features/auth/otp'
import { isVietnamese, toE164 } from '@/features/auth/phone'
import { signInWithProvider, useAuthProviders } from '@/features/auth/providers'
import { activationErrorText, rpc, type ActivationResult, type ActivationStart } from './api'
import { dobToIso, isInAppBrowser, yearOptions } from './claimFlowLogic'

// Spec 37 · KP1 — kích hoạt bằng mã trên phiếu (/c/<mã>) trong 4 màn:
//   1. Hồ sơ của con + SĐT + email  →  2. Mã xác thực qua email  →  3. Ngày sinh của con, họ tên, quan hệ, đồng ý  →  4. Xong.
// Đã đăng nhập (Google, hoặc tài khoản có sẵn) thì vào thẳng màn 3. Không đặt mật khẩu (KP-R1).

type Step = 'contact' | 'otp' | 'confirm' | 'done'
type Relationship = 'father' | 'mother' | 'guardian' | 'other'

export function ClaimFlow({ code, maskedName, schoolName }: { code: string; maskedName?: string | null; schoolName?: string | null }) {
  const { t, i18n } = useTranslation()
  const qc = useQueryClient()
  const { session, refreshAccount } = useAuth()
  const providers = useAuthProviders()
  const vnChannel = useSetting<string>('auth.otp_vn_channel', 'email').value

  const [step, setStep] = useState<Step>(session ? 'confirm' : 'contact')
  const [dial, setDial] = useState('84')
  const [local, setLocal] = useState('')
  const [email, setEmail] = useState('')
  const [sent, setSent] = useState<OtpSent | null>(null)
  const [ticket, setTicket] = useState('')
  const [result, setResult] = useState<ActivationResult | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const phone = toE164(dial, local)
  const foreign = phone ? !isVietnamese(phone) : dial !== '84'
  const viaEmail = foreign || vnChannel !== 'zalo'
  const next = `/c/${code}`

  async function sendOtp() {
    const r = await callOtp<OtpSent>({ action: 'send', purpose: 'signup', phone, email: viaEmail ? email.trim() : undefined, lang: i18n.language })
    setSent(r)
    setStep('otp')
  }

  async function onContact(e: FormEvent) {
    e.preventDefault()
    if (!phone) return setError(t('auth.invalidPhone'))
    setBusy(true)
    setError(null)
    try {
      await sendOtp()
    } catch (err) {
      setError(otpErrorText(t, err))
    } finally {
      setBusy(false)
    }
  }

  if (step === 'done' && result) return <ClaimDone studentId={result.student_id} />

  return (
    <div className="mx-auto max-w-md space-y-5">
      {isInAppBrowser(navigator.userAgent) && (
        <p className="rounded-xl bg-gold/25 p-3 text-sm text-brown">{t('claimFlow.inAppBrowser')}</p>
      )}
      <div className="flex items-center gap-3">
        <Mascot className="h-14 w-14 shrink-0" />
        <div className="min-w-0">
          <h1 className="text-xl font-bold">{t('activation.profileOf', { name: maskedName })}</h1>
          {schoolName && <p className="text-sm text-navy/65">{schoolName}</p>}
        </div>
      </div>
      <p className="text-sm text-navy/55">{t('claimFlow.stepOf', { n: step === 'contact' ? 1 : step === 'otp' ? 2 : 3 })}</p>

      {step === 'contact' && (
        <Card className="space-y-4 p-4">
          <p className="font-semibold">{t('claimFlow.contactIntro')}</p>
          <form onSubmit={onContact} className="space-y-4">
            <PhoneField dial={dial} onDial={setDial} value={local} onChange={setLocal} label={t('signup.parentPhone') + ' *'} hint={viaEmail ? null : undefined} />
            {viaEmail && (
              <Field label={t('signup.parentEmail') + ' *'} hint={t('claimFlow.emailHint')}>
                <Input type="email" required autoComplete="email" inputMode="email" value={email} onChange={(e) => setEmail(e.target.value)} />
              </Field>
            )}
            <FormError message={error} />
            <Button type="submit" size="full" disabled={busy || !local.trim() || (viaEmail && !email.trim())}>
              {busy ? t('common.loading') : t(viaEmail ? 'claimFlow.sendEmailCode' : 'signup.sendCode')}
            </Button>
          </form>
          {providers.google && (
            <Button type="button" variant="outline" size="full" onClick={() => signInWithProvider('google', next)}>
              {t('claimFlow.continueGoogle')}
            </Button>
          )}
          <p className="text-center text-sm">
            {t('signup.haveAccount')}{' '}
            <Link to={`/login?tab=parent&next=${encodeURIComponent(next)}`} className="font-semibold text-bronze">{t('common.login')}</Link>
          </p>
        </Card>
      )}

      {step === 'otp' && sent && (
        <Card className="space-y-3 p-4">
          {sent.channel === 'email' && <p className="text-sm text-navy/70">{t('claimFlow.checkSpam')}</p>}
          <OtpStep
            sent={sent}
            onBack={() => setStep('contact')}
            onResend={sendOtp}
            onVerified={(tk) => {
              setTicket(tk)
              setError(null)
              setStep('confirm')
            }}
          />
        </Card>
      )}

      {step === 'confirm' && (
        <ConfirmStep
          code={code}
          signedIn={Boolean(session)}
          ticket={ticket}
          verifiedPhone={phone}
          viaEmail={viaEmail}
          onDone={async (r) => {
            setResult(r)
            setStep('done')
            await refreshAccount()
            qc.invalidateQueries({ queryKey: ['my_children'] })
          }}
        />
      )}
    </div>
  )
}

function ConfirmStep({
  code,
  signedIn,
  ticket,
  verifiedPhone,
  viaEmail,
  onDone,
}: {
  code: string
  signedIn: boolean
  ticket: string
  verifiedPhone: string | null
  viaEmail: boolean
  onDone: (r: ActivationResult) => Promise<void>
}) {
  const { t, i18n } = useTranslation()
  const [day, setDay] = useState('')
  const [month, setMonth] = useState('')
  const [year, setYear] = useState('')
  const [parentName, setParentName] = useState('')
  const [relationship, setRelationship] = useState<Relationship | ''>('')
  const [dial, setDial] = useState('84')
  const [local, setLocal] = useState('')
  const [terms, setTerms] = useState(false)
  const [classPhoto, setClassPhoto] = useState(false)
  const [photo, setPhoto] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [accountMade, setAccountMade] = useState(signedIn)
  const years = useMemo(() => yearOptions(new Date()), [])

  const dob = dobToIso(day, month, year)
  // Đăng nhập bằng Google / tài khoản có sẵn: chưa có SĐT ở luồng này nên hỏi thêm (KP-R8)
  const askPhone = signedIn
  const extraPhone = askPhone ? toE164(dial, local) : null
  const valid = Boolean(dob) && Boolean(relationship) && terms && (accountMade || parentName.trim().length >= 2) && (!askPhone || Boolean(extraPhone))

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!dob) return setError(t('claimFlow.dobInvalid'))
    setBusy(true)
    setError(null)
    try {
      // 1. Tạo tài khoản (chưa đăng nhập): không mật khẩu, máy chủ trả mật khẩu ngẫu nhiên để đăng nhập ngay
      if (!accountMade) {
        try {
          const r = await callOtp<{ login: { phone: string } | { email: string }; password: string }>({
            action: 'complete', ticket, full_name: parentName.trim(), passwordless: true, lang: i18n.language === 'en' ? 'en' : 'vi',
          })
          const { error: e2 } = await supabase!.auth.signInWithPassword({ ...r.login, password: r.password })
          if (e2) throw e2
        } catch (err) {
          setError(otpErrorText(t, err))
          setBusy(false)
          return
        }
        setAccountMade(true)
      }
      // 2. Kiểm tra mã và ngày sinh
      const start = await rpc<ActivationStart & { blocked?: string }>('claim_start', { p_code: code })
      if (start.blocked) {
        setError(t(`claimFlow.blocked.${start.blocked}`, { defaultValue: t('errors.generic') }))
        setBusy(false)
        return
      }
      if (!start.trusted) {
        const v = await rpc<{ ok: boolean; attempts_left?: number }>('claim_verify_identity', { p_code: code, p_answer: dob })
        if (!v.ok) {
          setError(v.attempts_left ? t('claimFlow.dobWrong', { count: v.attempts_left }) : t('claimFlow.blocked.identity_locked'))
          setBusy(false)
          return
        }
      }
      // 3. Hoàn tất liên kết
      const r = await rpc<ActivationResult>('claim_complete', {
        p_code: code,
        p_data: {
          identity_answer: dob,
          relationship,
          parent_name: parentName.trim() || undefined,
          parent_phone: (askPhone ? extraPhone : verifiedPhone) || undefined,
          consents: { terms: true, privacy: true, class_photo: classPhoto, photo },
        },
      })
      await onDone(r)
    } catch (err) {
      const msg = String((err as { message?: string })?.message ?? '')
      setError(msg === 'no_dob' || msg === 'identity_locked' ? t(`claimFlow.blocked.${msg}`) : activationErrorText(t, err))
      setBusy(false)
    }
  }

  return (
    <form onSubmit={submit}>
      <Card className="space-y-4 p-4">
        <h2 className="text-lg font-bold">{t('activation.identityTitle')}</h2>
        <fieldset className="space-y-1">
          <legend className="text-sm font-semibold">{t('claimFlow.dobLabel')} *</legend>
          <div className="grid grid-cols-3 gap-2">
            <Select className="pl-2 pr-6" aria-label={t('claimFlow.day')} value={day} onChange={(e) => setDay(e.target.value)}>
              <option value="">{t('claimFlow.day')}</option>
              {Array.from({ length: 31 }, (_, i) => i + 1).map((d) => <option key={d} value={d}>{d}</option>)}
            </Select>
            <Select className="pl-2 pr-6" aria-label={t('claimFlow.month')} value={month} onChange={(e) => setMonth(e.target.value)}>
              <option value="">{t('claimFlow.month')}</option>
              {Array.from({ length: 12 }, (_, i) => i + 1).map((m) => <option key={m} value={m}>{m}</option>)}
            </Select>
            <Select className="pl-2 pr-6" aria-label={t('claimFlow.year')} value={year} onChange={(e) => setYear(e.target.value)}>
              <option value="">{t('claimFlow.year')}</option>
              {years.map((y) => <option key={y} value={y}>{y}</option>)}
            </Select>
          </div>
          <p className="text-xs text-navy/55">{t('claimFlow.dobHint')}</p>
        </fieldset>
        {!accountMade && (
          <Field label={t('signup.parentName') + ' *'} hint={t('signup.parentNameHint')}>
            <Input autoComplete="name" value={parentName} onChange={(e) => setParentName(e.target.value)} />
          </Field>
        )}
        {askPhone && (
          <PhoneField dial={dial} onDial={setDial} value={local} onChange={setLocal} label={t('signup.parentPhone') + ' *'} hint={null} />
        )}
        <Field label={t('activation.relationshipTitle') + ' *'}>
          <Select value={relationship} onChange={(e) => setRelationship(e.target.value as Relationship)}>
            <option value="">—</option>
            {(['father', 'mother', 'guardian', 'other'] as const).map((r) => <option key={r} value={r}>{t(`relationship.${r}`)}</option>)}
          </Select>
        </Field>
        <div className="space-y-2">
          <Checkbox label={t('activation.consent.terms')} checked={terms} onChange={(e) => setTerms(e.target.checked)} />
          <p className="-mt-1 pl-8 text-sm">
            <Link to="/terms" target="_blank" className="text-bronze underline">{t('pages.terms')}</Link>
            {' · '}
            <Link to="/privacy" target="_blank" className="text-bronze underline">{t('pages.privacy')}</Link>
          </p>
          <Checkbox label={t('claimFlow.classPhoto')} checked={classPhoto} onChange={(e) => setClassPhoto(e.target.checked)} />
          <Checkbox label={t('activation.consent.photo')} checked={photo} onChange={(e) => setPhoto(e.target.checked)} />
        </div>
        {!viaEmail && !accountMade && <p className="text-xs text-navy/55">{t('claimFlow.noPasswordNote')}</p>}
        <FormError message={error} />
        <Button type="submit" size="full" disabled={busy || !valid}>
          {busy ? t('common.loading') : t('claimFlow.finish')}
        </Button>
      </Card>
    </form>
  )
}

/** Màn 4 · Xong: hướng dẫn cài app ra màn hình chính rồi vào hồ sơ của con. */
function ClaimDone({ studentId }: { studentId: string }) {
  const { t } = useTranslation()
  const ios = /iPhone|iPad|iPod/i.test(navigator.userAgent)
  return (
    <div className="mx-auto flex max-w-md flex-col items-center gap-4 py-4 text-center">
      <Mascot className="h-28 w-28" />
      <PartyPopper className="h-8 w-8 text-bronze" />
      <h1 className="text-2xl font-bold">{t('activation.welcome')}</h1>
      <Card className="w-full space-y-2 p-4 text-left">
        <p className="flex items-center gap-2 font-semibold"><Smartphone className="h-5 w-5 text-bronze" /> {t('claimFlow.installTitle')}</p>
        <p className="text-sm text-navy/75">{t(ios ? 'claimFlow.installIos' : 'claimFlow.installAndroid')}</p>
        <p className="text-sm text-navy/75">{t('claimFlow.nextTime')}</p>
      </Card>
      <Button asChild size="full">
        <Link to={`/app/children/${studentId}`}>{t('claimFlow.openChild')}</Link>
      </Button>
    </div>
  )
}
