import { Link, useParams } from 'react-router'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ArrowLeft } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { Card } from '@/components/ui/card'
import type { GameSummary } from './gameCode'

interface Row {
  student_id: string
  full_name: string
  student_code: string
  grade_class: string | null
  linked: boolean
  summary: GameSummary
}

/** Spec 40 · Thầy cô xem kết quả tập trong game của lớp, 7 ngày gần nhất. Xếp theo tên, không xếp hạng các con. */
export function GameClassPage() {
  const { classId = '' } = useParams()
  const { t, i18n } = useTranslation()
  const board = useQuery({
    queryKey: ['game_class_board', classId],
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('game_class_board', { p_class_id: classId })
      if (error) throw error
      return data as Row[]
    },
  })
  const date = (s: string | null) => (s ? new Date(`${s}T00:00:00`).toLocaleDateString(i18n.language === 'en' ? 'en-GB' : 'vi-VN') : '')

  return (
    <div className="space-y-4">
      <Link to={`/coach/classes/${classId}`} className="inline-flex items-center gap-1 text-sm font-semibold text-bronze"><ArrowLeft className="h-4 w-4" /> {t('gameLink.backClass')}</Link>
      <h1 className="text-2xl font-bold">{t('gameLink.classTitle')}</h1>
      <p className="text-navy/70">{t('gameLink.classIntro')}</p>
      {board.isPending ? (
        <p className="text-navy/60">{t('common.loading')}</p>
      ) : board.isError ? (
        <p className="text-red-700">{t('errors.loadFailed')}</p>
      ) : (
        <>
          <p className="font-semibold">{t('gameLink.linkedCount', { n: board.data.filter((r) => r.linked).length, total: board.data.length })}</p>
          <Card className="overflow-x-auto p-0">
            <table className="w-full min-w-[640px] text-left text-sm">
              <thead className="border-b border-navy/10 text-navy/60">
                <tr>
                  {['colName', 'colLevel', 'colDays', 'colShots', 'colHits', 'colAnswers', 'colLast'].map((k) => <th key={k} className="px-3 py-2 font-semibold">{t(`gameLink.${k}`)}</th>)}
                </tr>
              </thead>
              <tbody>
                {board.data.map((r) => (
                  <tr key={r.student_id} className="border-b border-navy/5 last:border-0">
                    <td className="px-3 py-3">
                      <Link to={`/coach/students/${r.student_id}`} className="font-semibold">{r.full_name}</Link>
                      <span className="block text-navy/60">{r.student_code}</span>
                      {(r.linked || r.summary.last_day) && <Link to={`/noi-game/buoi-tap/${r.student_id}`} className="inline-block py-1 font-semibold text-bronze">{t('gameLink.rangeOpen')}</Link>}
                    </td>
                    {!r.linked && !r.summary.last_day ? (
                      <td colSpan={6} className="px-3 py-3 text-navy/60">{t('gameLink.notLinked')}</td>
                    ) : (
                      <>
                        <td className="px-3 py-3">{r.summary.level ?? ''}</td>
                        <td className="px-3 py-3">{r.summary.days7}</td>
                        <td className="px-3 py-3">{r.summary.shots7}</td>
                        <td className="px-3 py-3">{r.summary.hits7}</td>
                        <td className="px-3 py-3">{r.summary.answers7 ? `${r.summary.correct7}/${r.summary.answers7}` : ''}</td>
                        <td className="px-3 py-3">{date(r.summary.last_day)}</td>
                      </>
                    )}
                  </tr>
                ))}
              </tbody>
            </table>
          </Card>
        </>
      )}
    </div>
  )
}
