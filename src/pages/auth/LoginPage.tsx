import { useState, type FormEvent } from 'react'
import { Link, Navigate, useNavigate, useSearchParams } from 'react-router'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { useAuth, WORKSPACE_PATH } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Field, FormError, Input } from '@/components/ui/form'
import { FullPageSpinner } from '@/auth/RequireWorkspace'
import { parseIdentifier } from '@/features/auth/phone'
import { cn } from '@/lib/utils'
import { formatDateTime } from '@/lib/i18nField'
import { QuickSignIn } from '@/features/auth/QuickSignIn'
import { Card } from '@/components/ui/card'
import { useGuardianClaims } from '@/features/findchild/ClaimChildrenPage'
import { claimsSkipped, safeNext, pendingSso } from '@/features/auth/loginLink'
import { useMyIdentity } from '@/features/auth/providers'

type Tab = 'parent' | 'player' | 'staff' | 'student'
const TABS: Tab[] = ['parent', 'player', 'staff', 'student']

export function LoginPage() {
  const { t } = useTranslation()
  const { session, loading, workspaces } = useAuth()
  const [params] = useSearchParams()
  const asked = params.get('tab') as Tab
  const [tab, setTab] = useState<Tab>(TABS.includes(asked) ? asked : 'parent')
  const identity = useMyIdentity(session?.user.id)
  // Spec 34 mục 2.1: các con đăng ký bằng email (đã xác thực) của tài khoản → hỏi "Đây có phải các con của anh/chị?"
  const claims = useGuardianClaims(session?.user.id, Boolean(identity.data) && !identity.data?.needs_onboarding && !claimsSkipped())

  if (loading || (session && (identity.isPending || claims.isFetching))) return <FullPageSpinner />
  if (session) {
    // Không có ?next (ví dụ bị đưa về đây sau Google) mà còn yêu cầu SSO đang dở → đi tiếp yêu cầu đó
    const next = safeNext(params.get('next')) ?? pendingSso()
    const withNext = (path: string) => (next ? `${path}?next=${encodeURIComponent(next)}` : path)
    // Tài khoản mới (đăng nhập Google / email lần đầu…): hỏi họ tên, năm sinh, loại tài khoản và sinh mã VNC
    if (identity.data?.needs_onboarding) return <Navigate to={withNext('/welcome')} replace />
    if ((claims.data?.length ?? 0) > 0 && !claimsSkipped()) return <Navigate to={withNext('/claim-children')} replace />
    if (next) return <Navigate to={next} replace />
    if (workspaces.length === 1) return <Navigate to={WORKSPACE_PATH[workspaces[0]]} replace />
    return <Navigate to="/choose" replace />
  }

  return (
    <div className="mx-auto max-w-md space-y-5">
      <h1 className="text-2xl font-bold">{t('pages.login')}</h1>
      <div role="tablist" className="grid grid-cols-2 gap-1 rounded-xl bg-navy/5 p-1 sm:grid-cols-4">
        {TABS.map((k) => (
          <button
            key={k}
            role="tab"
            type="button"
            aria-selected={tab === k}
            onClick={() => setTab(k)}
            className={cn('min-h-11 rounded-lg px-2 text-sm font-semibold', tab === k ? 'bg-white shadow-sm' : 'text-navy/60')}
          >
            {t(`auth.tab.${k}`)}
          </button>
        ))}
      </div>
      {tab !== 'student' && <QuickSignIn />}
      {(tab === 'parent' || tab === 'player') && <PasswordLogin key={tab} mode="parent" as={tab} />}
      {tab === 'staff' && <PasswordLogin mode="staff" />}
      {tab === 'student' && <StudentLogin />}
      {tab === 'parent' && (
        <Card className="space-y-2 p-4">
          <p className="text-sm text-navy/70">{t('findPhone.loginHint')}</p>
          <Button asChild variant="outline" size="full">
            <Link to="/app/find-phone">{t('findPhone.title')}</Link>
          </Button>
        </Card>
      )}
    </div>
  )
}

/**
 * Phụ huynh và người chơi (golfer người lớn, cùng một loại tài khoản): SĐT hoặc email + mật khẩu
 * (F1 bước 4 — không gửi OTP mỗi lần đăng nhập để tiết kiệm). Thành viên/HLV: email + mật khẩu.
 */
function PasswordLogin({ mode, as = 'parent' }: { mode: 'parent' | 'staff'; as?: 'parent' | 'player' }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [params] = useSearchParams()
  const [identifier, setIdentifier] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    if (!supabase) return setError(t('status.notConfigured'))
    const id = mode === 'staff' ? { email: identifier.trim().toLowerCase() } : parseIdentifier(identifier)
    if (!id) return setError(t('auth.invalidIdentifier'))
    setBusy(true)
    setError(null)
    const { error: err } = await supabase.auth.signInWithPassword({ ...id, password })
    setBusy(false)
    if (err) {
      const m = err.message.toLowerCase()
      setError(
        // Spec 16: SĐT đăng ký qua email chưa xác minh → Supabase không cho đăng nhập bằng SĐT
        'phone' in id && (m.includes('phone') || m.includes('confirm'))
          ? t('auth.useEmailLogin')
          : m.includes('invalid')
          ? t(mode === 'parent' ? 'auth.invalidCredentialsParent' : 'auth.invalidCredentials')
          : m.includes('confirm')
            ? t('auth.emailNotConfirmed')
            : m.includes('banned')
              ? t('auth.suspended')
              : err.message,
      )
      return
    }
    const next = params.get('next')
    navigate(next ? `/login?next=${encodeURIComponent(next)}` : '/login', { replace: true })
  }

  return (
    <form onSubmit={onSubmit} className="space-y-4">
      <Field label={mode === 'parent' ? t('auth.phoneOrEmail') : t('auth.email')}>
        <Input
          type={mode === 'staff' ? 'email' : 'text'}
          inputMode={mode === 'staff' ? 'email' : 'text'}
          autoComplete="username"
          required
          value={identifier}
          onChange={(e) => setIdentifier(e.target.value)}
          placeholder={mode === 'parent' ? '0912 345 678' : undefined}
        />
      </Field>
      <Field label={t('auth.password')}>
        <Input type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
      </Field>
      <FormError message={error} />
      <Button type="submit" size="full" disabled={busy}>
        {busy ? t('common.loading') : t('common.login')}
      </Button>
      <div className="flex flex-wrap justify-between gap-2 text-sm">
        <Link to="/forgot-password" className="font-semibold text-bronze underline-offset-4 hover:underline">
          {t('auth.forgotLink')}
        </Link>
        {mode === 'parent' && (
          <Link
            to={`/signup?as=${as}${params.get('next') ? `&next=${encodeURIComponent(params.get('next')!)}` : ''}`}
            className="font-semibold text-bronze underline-offset-4 hover:underline"
          >
            {t('auth.noAccountSignup')}
          </Link>
        )}
      </div>
    </form>
  )
}

/**
 * Học viên: tên đăng nhập + PIN 6 số do phụ huynh tạo (F7). Đăng nhập qua Edge Function (đếm số lần sai,
 * sai 5 lần khoá 15 phút) rồi nhận phiên Supabase.
 */
function StudentLogin() {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [username, setUsername] = useState('')
  const [pin, setPin] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    if (!supabase) return setError(t('status.notConfigured'))
    setBusy(true)
    setError(null)
    const { data, error: err } = await supabase.functions.invoke('student-accounts', {
      body: { action: 'login', username: username.trim().toLowerCase(), pin },
    })
    if (err || !data) {
      setBusy(false)
      return setError(t('errors.generic'))
    }
    if (data.error) {
      setBusy(false)
      setPin('')
      return setError(
        data.error === 'locked'
          ? t('studentAccount.loginLocked', { time: formatDateTime(data.locked_until, i18n.language) })
          : data.error === 'disabled'
            ? t('studentAccount.loginDisabled')
            : data.remaining
              ? t('studentAccount.loginWrongLeft', { count: data.remaining })
              : t('studentAccount.loginWrong'),
      )
    }
    const { error: se } = await supabase.auth.setSession({ access_token: data.access_token, refresh_token: data.refresh_token })
    setBusy(false)
    if (se) return setError(t('errors.generic'))
    navigate('/login', { replace: true })
  }

  return (
    <form onSubmit={onSubmit} className="space-y-4">
      <Field label={t('studentAccount.username')}>
        <Input autoCapitalize="none" autoComplete="username" required value={username} onChange={(e) => setUsername(e.target.value)} className="font-mono" />
      </Field>
      <Field label={t('studentAccount.pin')}>
        <Input type="password" inputMode="numeric" maxLength={6} autoComplete="current-password" required value={pin}
          onChange={(e) => setPin(e.target.value.replace(/\D/g, ''))} className="font-mono text-lg tracking-[0.5em]" />
      </Field>
      <FormError message={error} />
      <Button type="submit" size="full" disabled={busy || pin.length !== 6}>
        {busy ? t('common.loading') : t('common.login')}
      </Button>
      <p className="text-sm text-navy/60">{t('studentAccount.forgotPinHint')}</p>
    </form>
  )
}
