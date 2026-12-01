import { useState } from 'react'
import { useMutation } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { Copy, Link2 } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { formatDateTime } from '@/lib/i18nField'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { FormError } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'

interface LoginLink {
  url: string
  expires_at: string
  guardian_name: string | null
  guardian_phone: string | null
  message_vi: string
}

/** Spec 34 mục 2.3 · Admin tạo đường dẫn đăng nhập /vao/… cho phụ huynh của học viên, để dán vào Zalo */
export function LoginLinkButton({ studentId }: { studentId: string }) {
  const { t, i18n } = useTranslation()
  const toast = useToast()
  const [link, setLink] = useState<LoginLink | null>(null)
  const create = useMutation({
    mutationFn: async () => {
      const { data, error } = await supabase!.rpc('login_link_create', { p_student: studentId })
      if (error) throw error
      return data as LoginLink
    },
    onSuccess: setLink,
  })
  const copy = async (text: string) => {
    try {
      await navigator.clipboard.writeText(text)
      toast(t('common.copied'))
    } catch {
      toast(text)
    }
  }

  return (
    <>
      <Button size="sm" variant="outline" disabled={create.isPending} onClick={() => create.mutate()}>
        <Link2 className="h-4 w-4" /> {t('loginLink.create')}
      </Button>
      {create.isError && (
        <FormError message={String(create.error?.message ?? '').startsWith('no_guardian') ? t('loginLink.noGuardian') : t('errors.generic')} />
      )}
      {link && (
        <Card className="w-full space-y-2 p-3">
          <p className="text-sm text-navy/70">
            {t('loginLink.forGuardian', { name: link.guardian_name ?? '—', phone: link.guardian_phone ?? '—' })}
          </p>
          <p className="font-mono text-sm break-all">{link.url}</p>
          <p className="text-sm text-navy/60">{t('loginLink.expires', { at: formatDateTime(link.expires_at, i18n.language) })}</p>
          <div className="flex flex-wrap gap-2">
            <Button size="sm" onClick={() => void copy(link.message_vi)}>
              <Copy className="h-4 w-4" /> {t('loginLink.copyMessage')}
            </Button>
            <Button size="sm" variant="outline" onClick={() => void copy(link.url)}>
              <Copy className="h-4 w-4" /> {t('loginLink.copyUrl')}
            </Button>
          </div>
        </Card>
      )}
    </>
  )
}
