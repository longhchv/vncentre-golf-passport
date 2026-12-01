import { useState, type FormEvent } from 'react'
import { Link } from 'react-router'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ArrowLeft } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Checkbox, Field, FormError, Input } from '@/components/ui/form'
import { Mascot } from '@/components/Mascot'
import { activationErrorText } from '@/features/activation/api'

const RELATIONSHIPS = ['mother', 'father', 'guardian', 'other'] as const

type PhoneResult = { result: 'pending' } | { result: 'already_linked' } | { result: 'not_found'; remaining: number } | { result: 'locked' }

/**
 * Spec 34 mục 2.2 · "Tìm lại hồ sơ của con": tên con + năm sinh + SĐT đã đăng ký (khi khác email hoặc chỉ có SĐT).
 * Khớp → yêu cầu chờ VN Centre duyệt (luồng step 11), không hiện thông tin con trước khi duyệt.
 */
export function FindByPhonePage() {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [form, setForm] = useState({ child_name: '', birth_year: '', phone: '' })
  const [relationship, setRelationship] = useState<string | null>(null)
  const [terms, setTerms] = useState(false)
  const [outcome, setOutcome] = useState<PhoneResult | null>(null)
  const set = (k: keyof typeof form) => (e: { target: { value: string } }) => setForm((f) => ({ ...f, [k]: e.target.value }))

  const submit = useMutation({
    mutationFn: async () => {
      const { data, error } = await supabase!.rpc('find_child_by_phone', {
        p_data: { ...form, relationship, consents: { terms, privacy: terms } },
      })
      if (error) throw error
      return data as PhoneResult
    },
    onSuccess: (r) => {
      qc.invalidateQueries({ queryKey: ['my_link_requests'] })
      setOutcome(r)
    },
  })

  function onSubmit(e: FormEvent) {
    e.preventDefault()
    setOutcome(null)
    submit.mutate()
  }

  if (outcome?.result === 'pending' || outcome?.result === 'already_linked') {
    return (
      <div className="mx-auto max-w-md space-y-4">
        <Card className="flex flex-col items-center gap-3 p-6 text-center">
          <Mascot className="h-20 w-20" />
          <h1 className="text-xl font-bold">{t(outcome.result === 'pending' ? 'findChild.pendingTitle' : 'findPhone.alreadyTitle')}</h1>
          <p className="text-navy/70">{t(outcome.result === 'pending' ? 'findPhone.pendingBody' : 'findPhone.alreadyBody')}</p>
          <Button asChild size="full">
            <Link to="/app">{t('parent.nav.home')}</Link>
          </Button>
        </Card>
      </div>
    )
  }

  const locked = outcome?.result === 'locked'
  const message =
    outcome?.result === 'not_found' ? t('findPhone.notFound', { count: outcome.remaining }) : locked ? t('findPhone.locked') : null
  const year = new Date().getFullYear()

  return (
    <div className="mx-auto max-w-md space-y-5">
      <Link to="/app" className="inline-flex items-center gap-1 text-sm font-semibold text-bronze">
        <ArrowLeft className="h-4 w-4" /> {t('parent.nav.home')}
      </Link>
      <div>
        <h1 className="text-2xl font-bold">{t('findPhone.title')}</h1>
        <p className="text-navy/65">{t('findPhone.intro')}</p>
      </div>
      <form onSubmit={onSubmit} className="space-y-4">
        <Card className="space-y-4 p-4">
          <Field label={t('findChild.childName') + ' *'}>
            <Input required value={form.child_name} onChange={set('child_name')} autoComplete="off" />
          </Field>
          <Field label={t('findPhone.birthYear') + ' *'}>
            <Input required inputMode="numeric" min={year - 100} max={year} type="number" value={form.birth_year} onChange={set('birth_year')} />
          </Field>
          <Field label={t('findPhone.phone') + ' *'} hint={t('findPhone.phoneHint')}>
            <Input required type="tel" inputMode="tel" autoComplete="tel" value={form.phone} onChange={set('phone')} />
          </Field>
        </Card>
        <Card className="space-y-3 p-4">
          <p className="font-semibold">{t('activation.relationshipTitle')}</p>
          <div className="grid grid-cols-2 gap-2">
            {RELATIONSHIPS.map((r) => (
              <Button key={r} type="button" variant={relationship === r ? 'primary' : 'outline'} onClick={() => setRelationship(r)}>
                {t(`relationship.${r}`)}
              </Button>
            ))}
          </div>
          <Checkbox label={t('activation.consent.terms')} checked={terms} onChange={(e) => setTerms(e.target.checked)} />
          <p className="-mt-2 pl-8 text-sm">
            <Link to="/terms" target="_blank" className="text-bronze underline">{t('pages.terms')}</Link>
            {' · '}
            <Link to="/privacy" target="_blank" className="text-bronze underline">{t('pages.privacy')}</Link>
          </p>
        </Card>
        <FormError message={message ?? (submit.isError ? activationErrorText(t, submit.error) : null)} />
        <Button type="submit" size="full" disabled={submit.isPending || !relationship || !terms || locked}>
          {submit.isPending ? t('common.loading') : t('findChild.submitRequest')}
        </Button>
      </form>
      <p className="text-center text-sm">
        <Link to="/app/find" className="font-semibold text-bronze">{t('findPhone.otherWay')}</Link>
      </p>
    </div>
  )
}
