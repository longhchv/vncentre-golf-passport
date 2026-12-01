import { useState } from 'react'
import { Navigate, useNavigate, useSearchParams } from 'react-router'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/auth/AuthProvider'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Checkbox, FormError } from '@/components/ui/form'
import { FullPageSpinner } from '@/auth/RequireWorkspace'
import { Mascot } from '@/components/Mascot'
import { safeNext, skipClaims } from '@/features/auth/loginLink'

export interface ClaimCandidate {
  student_id: string
  name_masked: string
  birth_year: number | null
  source: string | null
  school: string | null
}

/** Các con đăng ký bằng đúng email (đã xác thực) của tài khoản, chưa nối tài khoản nào (spec 34 mục 2.1) */
export function useGuardianClaims(userId: string | undefined, enabled = true) {
  return useQuery({
    queryKey: ['guardian_claims', userId],
    enabled: Boolean(userId) && enabled,
    staleTime: 60_000,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('my_guardian_claims')
      if (error) return [] as ClaimCandidate[]
      return (data ?? []) as ClaimCandidate[]
    },
  })
}

/** Màn "Đây có phải các con của anh/chị?": tick = con tôi; bỏ tick = không phải (không hỏi lại) */
export function ClaimChildrenPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const qc = useQueryClient()
  const [params] = useSearchParams()
  const { session, loading } = useAuth()
  const claims = useGuardianClaims(session?.user.id)
  const [unchecked, setUnchecked] = useState<Set<string>>(new Set())
  const next = safeNext(params.get('next'))
  const leave = () => navigate(next ? `/login?next=${encodeURIComponent(next)}` : '/login', { replace: true })

  const save = useMutation({
    mutationFn: async () => {
      const list = claims.data ?? []
      const { error } = await supabase!.rpc('my_guardian_claim', {
        p_claim: list.filter((c) => !unchecked.has(c.student_id)).map((c) => c.student_id),
        p_dismiss: list.filter((c) => unchecked.has(c.student_id)).map((c) => c.student_id),
      })
      if (error) throw error
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ['guardian_claims'] })
      await qc.invalidateQueries({ queryKey: ['my_children'] })
      await qc.invalidateQueries({ queryKey: ['account'] })
      leave()
    },
  })

  if (loading || claims.isPending) return <FullPageSpinner />
  if (!session) return <Navigate to="/login" replace />
  if ((claims.data ?? []).length === 0) return <Navigate to={next ?? '/login'} replace />

  const toggle = (id: string) =>
    setUnchecked((s) => {
      const n = new Set(s)
      if (n.has(id)) n.delete(id)
      else n.add(id)
      return n
    })

  return (
    <div className="mx-auto max-w-md space-y-4">
      <div className="flex items-center gap-3">
        <Mascot className="h-14 w-14 shrink-0" />
        <div>
          <h1 className="text-2xl font-bold">{t('claimKids.title')}</h1>
          <p className="text-navy/65">{t('claimKids.intro')}</p>
        </div>
      </div>
      <Card className="space-y-3 p-4">
        {claims.data!.map((c) => (
          <Checkbox
            key={c.student_id}
            checked={!unchecked.has(c.student_id)}
            onChange={() => toggle(c.student_id)}
            label={[
              c.name_masked,
              c.birth_year ? t('claimKids.born', { year: c.birth_year }) : null,
              c.school,
              c.source ? t(`claimKids.source.${c.source}`, { defaultValue: t('claimKids.source.other') }) : null,
            ].filter(Boolean).join(' · ')}
          />
        ))}
        <p className="text-sm text-navy/60">{t('claimKids.uncheckHint')}</p>
      </Card>
      <FormError message={save.isError ? t('errors.generic') : null} />
      <Button size="full" disabled={save.isPending} onClick={() => save.mutate()}>
        {save.isPending ? t('common.loading') : t('claimKids.confirm')}
      </Button>
      <Button variant="ghost" size="full" onClick={() => { skipClaims(); leave() }}>
        {t('claimKids.later')}
      </Button>
    </div>
  )
}
