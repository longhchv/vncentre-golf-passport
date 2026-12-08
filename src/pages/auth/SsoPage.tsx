import { useEffect, useRef, useState } from 'react'
import { Navigate, useLocation, useSearchParams } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/auth/AuthProvider'
import { Card } from '@/components/ui/card'
import { FullPageSpinner } from '@/auth/RequireWorkspace'
import { Mascot } from '@/components/Mascot'
import { clearSso, rememberSso } from '@/features/auth/loginLink'

/**
 * Spec 34 mục 2.4 · "Đăng nhập bằng VN Centre": /sso?app=<tên>&return=<địa chỉ>.
 * return phải là https và đúng tên miền của app trong cài đặt sso.apps (máy chủ kiểm tra: sso_check, sso_issue).
 * Chưa đăng nhập → trang đăng nhập rồi quay lại đây; đã đăng nhập → về return kèm ?code=<mã đổi một lần, 2 phút>.
 */
export function SsoPage() {
  const { t } = useTranslation()
  const location = useLocation()
  const [params] = useSearchParams()
  const { session, loading } = useAuth()
  const app = params.get('app') ?? ''
  const ret = params.get('return') ?? ''
  const [error, setError] = useState<string | null>(null)
  const started = useRef(false)

  const allowed = useQuery({
    queryKey: ['sso_check', app, ret],
    queryFn: async () => {
      const { data, error: err } = await supabase!.rpc('sso_check', { p_app: app, p_return: ret })
      if (err) throw err
      return Boolean(data)
    },
  })

  useEffect(() => {
    if (!session || allowed.data !== true || started.current) return
    started.current = true
    void supabase!.rpc('sso_issue', { p_app: app, p_return: ret }).then(({ data, error: err }) => {
      clearSso()
      if (err || !data?.redirect) return setError(t('sso.failed'))
      window.location.replace(data.redirect as string)
    })
  }, [session, allowed.data, app, ret, t])

  if (loading || allowed.isPending) return <FullPageSpinner />
  if (allowed.isError || allowed.data === false) {
    clearSso()
    return (
      <div className="mx-auto max-w-md">
        <Card className="flex flex-col items-center gap-3 p-6 text-center">
          <Mascot className="h-20 w-20" />
          <h1 className="text-xl font-bold">{t('sso.notAllowedTitle')}</h1>
          <p className="text-navy/70">{t('sso.notAllowed')}</p>
        </Card>
      </div>
    )
  }
  if (!session) {
    rememberSso(location.pathname + location.search)
    return <Navigate to={`/login?next=${encodeURIComponent(location.pathname + location.search)}`} replace />
  }
  if (error) return <p className="mx-auto max-w-md text-red-700">{error}</p>
  return <FullPageSpinner />
}
