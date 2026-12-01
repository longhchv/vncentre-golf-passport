import { useState, type FormEvent } from 'react'
import { useNavigate } from 'react-router'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Field, FormError, Input } from '@/components/ui/form'
import { FullPageSpinner } from '@/auth/RequireWorkspace'

// Độ dài tối thiểu lấy từ app_settings 'password.min_length' (public); 8 là giá trị dự phòng
const FALLBACK_MIN = 8

type LinkType = 'recovery' | 'invite'

/** Đọc link: ?token_hash=…&type=recovery|invite (link mới) hoặc #error_code=… (Supabase trả về khi link cũ đã hết hạn / đã dùng). */
function readLink(): { tokenHash: string | null; type: LinkType; failed: boolean } {
  const q = new URLSearchParams(window.location.search)
  const h = new URLSearchParams(window.location.hash.replace(/^#/, ''))
  const type = q.get('type') === 'invite' ? 'invite' : 'recovery'
  return { tokenHash: q.get('token_hash'), type, failed: Boolean(h.get('error_code') || q.get('error_code')) }
}

/**
 * Trang đặt mật khẩu mới: mở từ link đặt lại mật khẩu hoặc link mời nhân viên.
 * Link mang token_hash và chỉ được xác minh khi người dùng bấm "Tiếp tục": Zalo, Messenger, máy quét email
 * mở trước link để làm ô xem trước sẽ không làm mất mã dùng một lần.
 */
export function ResetPasswordPage() {
  const { t } = useTranslation()
  const { session, loading } = useAuth()
  const navigate = useNavigate()
  const [link, setLink] = useState(readLink)
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  async function onContinue() {
    if (!link.tokenHash) return
    setBusy(true)
    setError(null)
    const { error: err } = await supabase!.auth.verifyOtp({ token_hash: link.tokenHash, type: link.type })
    setBusy(false)
    // Bỏ token khỏi địa chỉ: tải lại trang không xác minh lại một mã đã dùng
    window.history.replaceState(null, '', window.location.pathname)
    setLink({ tokenHash: null, type: link.type, failed: Boolean(err) })
  }

  if (loading) return <FullPageSpinner />

  if (link.tokenHash) {
    return (
      <div className="mx-auto max-w-md space-y-4">
        <h1 className="text-2xl font-bold">{t('auth.newPassword')}</h1>
        <p className="text-navy/75">{t('auth.resetContinueIntro')}</p>
        <Button size="full" disabled={busy} onClick={onContinue}>
          {t('auth.resetContinue')}
        </Button>
      </div>
    )
  }

  if (!session) {
    return (
      <div className="mx-auto max-w-md space-y-3">
        <h1 className="text-2xl font-bold">{t('auth.newPassword')}</h1>
        <p className="text-navy/75">{t(link.failed ? 'auth.resetLinkUsed' : 'auth.resetLinkInvalid')}</p>
      </div>
    )
  }

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    let min = FALLBACK_MIN
    const setting = await supabase!.from('app_settings').select('value').eq('key', 'password.min_length').maybeSingle()
    if (typeof setting.data?.value === 'number') min = setting.data.value
    if (password.length < min) return setError(t('auth.passwordTooShort', { min }))
    if (password !== confirm) return setError(t('auth.passwordMismatch'))
    setBusy(true)
    const { error: err } = await supabase!.auth.updateUser({ password })
    setBusy(false)
    if (err) return setError(err.message)
    navigate('/login', { replace: true })
  }

  return (
    <form onSubmit={onSubmit} className="mx-auto max-w-md space-y-4">
      <h1 className="text-2xl font-bold">{t('auth.newPassword')}</h1>
      <Field label={t('auth.password')}>
        <Input type="password" autoComplete="new-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
      </Field>
      <Field label={t('auth.confirmPassword')}>
        <Input type="password" autoComplete="new-password" required value={confirm} onChange={(e) => setConfirm(e.target.value)} />
      </Field>
      <FormError message={error} />
      <Button type="submit" size="full" disabled={busy}>
        {t('common.save')}
      </Button>
    </form>
  )
}
