import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Printer } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { usePublicBaseUrl } from '@/lib/settings'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { useToast } from '@/components/ui/toast'
import { buildClaimCardsHtml, openClaimCardsPrint, pickPrintable, type ClaimCardRow, type ClaimCardText } from './printClaimCards'

/** Spec 37 · KP4 — nút "In phiếu kết nối phụ huynh" (trang lớp của admin, màn lớp học của HLV). */
export function PrintClaimCardsButton({
  classId,
  className,
  schoolName,
  compact = false,
}: {
  classId: string
  className: string
  schoolName?: string | null
  compact?: boolean
}) {
  const { t, i18n } = useTranslation()
  const toast = useToast()
  const baseUrl = usePublicBaseUrl()
  const [busy, setBusy] = useState(false)

  const text = (): ClaimCardText => ({
    brand: t('printCards.brand'),
    sub: t('printCards.sub'),
    badge: t('printCards.badge'),
    hook: t('printCards.hook'),
    hookMark: t('printCards.hookMark'),
    backTitle: t('printCards.backTitle'),
    steps: [1, 2, 3].map((n) => ({ title: t(`printCards.step${n}`), body: t(`printCards.step${n}Body`) })),
    done: t('printCards.done'),
    nextTime: t('printCards.nextTime', { url: baseUrl.replace(/^https?:\/\//, '') }),
    help: t('printCards.help'),
    cut: t('printCards.cut'),
    docTitle: t('printCards.docTitle', { name: className }),
  })

  async function go() {
    setBusy(true)
    let missing: string[] = []
    let count = 0
    try {
      const r = await openClaimCardsPrint(async () => {
        const { data, error } = await supabase!.rpc('class_claim_codes', { p_class_id: classId })
        if (error) throw error
        const picked = pickPrintable((data ?? []) as ClaimCardRow[])
        missing = picked.missingDob
        count = picked.print.length
        if (!count) throw new Error('nothing_to_print')
        return buildClaimCardsHtml(picked.print, { baseUrl, className, schoolName, text: text(), lang: i18n.language })
      })
      if (r === 'blocked') toast(t('printCards.popupBlocked'), 'error')
      else if (missing.length) toast(t('printCards.missingDob', { names: missing.join(', ') }), 'error')
    } catch (e) {
      const msg = (e as Error)?.message
      toast(msg === 'nothing_to_print' ? t(missing.length ? 'printCards.missingDob' : 'printCards.nothing', { names: missing.join(', ') }) : t('errors.generic'), 'error')
    } finally {
      setBusy(false)
    }
  }

  if (compact) {
    return (
      <button
        type="button"
        onClick={go}
        disabled={busy}
        aria-label={t('printCards.button')}
        title={t('printCards.button')}
        className={cn('flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-white ring-1 ring-navy/10', busy && 'opacity-50')}
      >
        <Printer className="h-5 w-5 text-bronze" />
      </button>
    )
  }
  return (
    <Button size="sm" variant="outline" disabled={busy} onClick={go}>
      <Printer className="h-4 w-4" /> {t('printCards.button')}
    </Button>
  )
}
