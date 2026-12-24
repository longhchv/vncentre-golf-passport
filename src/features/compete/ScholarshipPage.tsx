import { Link, useParams } from 'react-router'
import { useTranslation } from 'react-i18next'
import { Briefcase, ChevronLeft, ExternalLink, Globe } from 'lucide-react'
import { useAuth } from '@/auth/AuthProvider'
import { Card } from '@/components/ui/card'
import { formatDate } from '@/lib/i18nField'
import { COUNTRIES, FUTURES_CHECKED, MAJORS, type Future } from './futures'
import { ScholarshipChecklist } from '@/features/profile/ScholarshipChecklist'

/** Lộ trình học bổng mở thẳng từ màn hình đầu (cùng nội dung với mục ở cuối hồ sơ). */
export function ParentScholarshipPage() {
  const { studentId = '' } = useParams()
  return <Page studentId={studentId} home="/app" />
}
export function StudentScholarshipPage() {
  const { studentId } = useAuth()
  const { t } = useTranslation()
  if (!studentId) return <p className="text-navy/60">{t('errors.loadFailed')}</p>
  return <Page studentId={studentId} home="/me" />
}
function Page({ studentId, home }: { studentId: string; home: string }) {
  const { t, i18n } = useTranslation()
  return (
    <div className="mx-auto max-w-2xl space-y-4">
      <Link to={home} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze"><ChevronLeft className="h-4 w-4" /> {t('parent.nav.home')}</Link>
      <ScholarshipChecklist studentId={studentId} />
      <section className="space-y-3">
        <h2 className="flex items-center gap-2 text-lg font-bold"><Globe className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.countries')}</h2>
        <List items={COUNTRIES} />
        <h2 className="flex items-center gap-2 pt-2 text-lg font-bold"><Briefcase className="h-5 w-5 text-bronze" aria-hidden /> {t('compete.majors')}</h2>
        <List items={MAJORS} />
        <p className="text-xs text-navy/55">{t('compete.futuresNote', { d: formatDate(FUTURES_CHECKED, i18n.language) })}</p>
      </section>
    </div>
  )
}
function List({ items }: { items: Future[] }) {
  const { i18n } = useTranslation()
  return (
    <Card className="divide-y divide-navy/10 px-4">
      {items.map((x) => {
        const [name, text] = i18n.language === 'en' ? x.en : x.vi
        return (
          <div key={x.key} className="space-y-1 py-3">
            <p className="font-semibold">{name}</p>
            <p className="text-sm text-navy/75">{text}</p>
            {x.links.length > 0 && (
              <p className="flex flex-wrap gap-x-4 text-sm font-semibold text-bronze">
                {x.links.map((l) => <a key={l.url} href={l.url} target="_blank" rel="noopener noreferrer" className="inline-flex min-h-9 items-center gap-1">{l.label} <ExternalLink className="h-3.5 w-3.5" aria-hidden /></a>)}
              </p>
            )}
          </div>
        )
      })}
    </Card>
  )
}
