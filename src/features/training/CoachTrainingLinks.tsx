/** Lối vào tập luyện của một học viên cho HLV (nhẹ, dùng được trong hồ sơ học viên mà không kéo theo các trang tập luyện). */
import { Link } from 'react-router'
import { useTranslation } from 'react-i18next'
import { CalendarCheck, ChevronRight, Route, Trophy } from 'lucide-react'
import { Card } from '@/components/ui/card'

export const coachTrainingBase = (studentId: string) => `/coach/students/${studentId}/training`

/** Các lối vào tập luyện của một bạn, dùng ở tab "Tập luyện" trên hồ sơ và ở trang tập luyện của HLV. */
export function CoachTrainingLinks({ studentId }: { studentId: string }) {
  const { t } = useTranslation()
  const base = coachTrainingBase(studentId)
  const items = [
    { to: `${base}/keep`, icon: CalendarCheck, title: t('training.keep.title'), hint: t('training.coachStudent.keepHint') },
    { to: `${base}/boost`, icon: Trophy, title: t('training.boost.title'), hint: t('training.boost.entry') },
    { to: `${base}/path`, icon: Route, title: t('training.path.title'), hint: t('training.coachStudent.pathHint') },
  ]
  return (
    <div className="space-y-2">
      {items.map(({ to, icon: Icon, title, hint }) => (
        <Link key={to} to={to} className="block">
          <Card className="flex items-center gap-3 p-4 hover:bg-navy/5">
            <Icon className="h-6 w-6 shrink-0 text-bronze" />
            <div className="min-w-0 flex-1">
              <p className="font-semibold">{title}</p>
              <p className="text-sm text-navy/60">{hint}</p>
            </div>
            <ChevronRight className="h-5 w-5 shrink-0 text-bronze" />
          </Card>
        </Link>
      ))}
    </div>
  )
}
