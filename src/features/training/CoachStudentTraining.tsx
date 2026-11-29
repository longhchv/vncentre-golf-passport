/**
 * HLV · Tập luyện của một học viên (buổi kiểm tra trải nghiệm HLV nước ngoài, anh Long chốt 29/11/2026).
 * Trước đây HLV chỉ thấy tập luyện theo lớp, không mở được Giữ phong độ, Tăng tốc, Lộ trình của từng bạn, nên không duyệt được giờ.
 * Quyền giữ như máy chủ đang có: HLV lớp xem và sửa Giữ phong độ / Tăng tốc (training_keep_can_edit), duyệt giờ tuần
 * (training_keep_approve_hours), xem Lộ trình (chỉ gia đình mới sửa), xem thẻ thử thách (chỉ gia đình / các con mới nhập kết quả).
 */
import { Link, useParams } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ChevronLeft } from 'lucide-react'
import { ComingSoon } from '@/components/ComingSoon'
import { supabase } from '@/lib/supabase'
import { useTrainingEnabled } from './api'
import { BoostForm } from './BoostForm'
import { KeepForm } from './KeepForm'
import { JuniorPath } from './JuniorPath'
import { ChallengeEntry } from './JuniorTraining'
import { CoachTrainingLinks, coachTrainingBase } from './CoachTrainingLinks'

function useStudentName(studentId: string) {
  return useQuery({
    queryKey: ['coach_student_name', studentId],
    enabled: Boolean(studentId),
    queryFn: async () => {
      const { data, error } = await supabase!.from('students').select('full_name').eq('id', studentId).maybeSingle()
      if (error) throw error
      return (data as { full_name: string } | null)?.full_name ?? null
    },
  })
}

function Gate({ children }: { children: React.ReactNode }) {
  const enabled = useTrainingEnabled()
  const { t } = useTranslation()
  if (enabled.isPending) return <p className="text-navy/60">{t('common.loading')}</p>
  if (!enabled.data) return <ComingSoon title={t('training.title')} />
  return <>{children}</>
}

/** /coach/students/:studentId/training */
export function CoachStudentTrainingPage() {
  const { studentId = '' } = useParams()
  const { t } = useTranslation()
  const name = useStudentName(studentId)
  return (
    <Gate>
      <div className="mx-auto max-w-lg space-y-5">
        <Link to={`/coach/students/${studentId}?tab=training`} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze">
          <ChevronLeft className="h-4 w-4" /> {name.data ?? t('training.back')}
        </Link>
        <div>
          <h1 className="text-2xl font-bold">{t('training.title')}</h1>
          {name.data && <p className="text-sm text-navy/60">{name.data}</p>}
        </div>
        <p className="text-sm text-navy/70">{t('training.coachStudent.intro')}</p>
        <CoachTrainingLinks studentId={studentId} />
      </div>
    </Gate>
  )
}

export function CoachStudentKeepPage() {
  const { studentId = '' } = useParams()
  return <Gate><KeepForm studentId={studentId} base={coachTrainingBase(studentId)} /></Gate>
}

export function CoachStudentBoostPage() {
  const { studentId = '' } = useParams()
  return <Gate><BoostForm studentId={studentId} base={coachTrainingBase(studentId)} /></Gate>
}

export function CoachStudentPathPage() {
  const { studentId = '' } = useParams()
  return <Gate><JuniorPath studentId={studentId} back={coachTrainingBase(studentId)} /></Gate>
}

/** Thẻ thử thách mở từ Giữ phong độ: HLV xem, không nhập thay gia đình. */
export function CoachStudentChallengePage() {
  const { studentId = '', challengeId = '' } = useParams()
  return <Gate><ChallengeEntry studentId={studentId} challengeId={challengeId} back={`${coachTrainingBase(studentId)}/keep`} /></Gate>
}
