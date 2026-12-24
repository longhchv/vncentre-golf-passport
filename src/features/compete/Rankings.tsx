import { useEffect, useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { supabase } from '@/lib/supabase'
import { errorMessage } from '@/lib/db'
import { formatDate } from '@/lib/i18nField'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Field, FormError, Input } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'
import { vnToday } from '@/features/training/planner'

type Source = 'vga' | 'wagr' | 'snag'
export interface Ranking { source: Source; rank: number; division?: string | null; as_of?: string | null; source_url?: string | null; tied?: boolean; players?: number | null }

export function useRankings(studentId: string) {
  return useQuery({
    queryKey: ['student_rankings', studentId],
    enabled: Boolean(studentId),
    retry: false,
    staleTime: 5 * 60_000,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('student_rankings', { p_student_id: studentId })
      if (error) throw error
      return (data ?? []) as Ranking[]
    },
  })
}

/** Thứ hạng hiện tại: VGA Junior, WAGR, SNAG Golf League. Bảng nào chưa có hạng thì không hiện. */
export function RankStrip({ studentId }: { studentId: string }) {
  const { t, i18n } = useTranslation()
  const q = useRankings(studentId)
  const list = (['wagr', 'vga', 'snag'] as const).flatMap((s) => q.data?.find((r) => r.source === s) ?? [])
  if (!list.length) return null
  return (
    <section aria-label={t('compete.rankings')} className="flex gap-2">
      {list.map((r) => (
        <Card key={r.source} className="min-w-0 flex-1 p-3 text-center">
          <p className="text-xs font-semibold text-navy/65">{t(`compete.rankSource.${r.source}`)}</p>
          <p className="text-2xl font-extrabold tabular-nums text-bronze">
            {r.tied ? 'T' : ''}{r.rank}{r.players ? <span className="text-sm font-semibold text-navy/50">/{r.players}</span> : null}
          </p>
          <p className="text-xs text-navy/55">{[r.division, r.as_of ? formatDate(r.as_of, i18n.language) : null].filter(Boolean).join(' · ')}</p>
        </Card>
      ))}
    </section>
  )
}

/** Admin nhập hạng VGA Junior, WAGR (hạng SNAG tự tính). */
export function RankingsAdmin({ studentId }: { studentId: string }) {
  const { t } = useTranslation()
  return (
    <Card className="space-y-4 p-4">
      <div>
        <h2 className="text-lg font-bold">{t('compete.rankings')}</h2>
        <p className="text-sm text-navy/65">{t('compete.rankAdminHint')}</p>
      </div>
      <RankForm studentId={studentId} source="vga" />
      <RankForm studentId={studentId} source="wagr" />
    </Card>
  )
}

function RankForm({ studentId, source }: { studentId: string; source: 'vga' | 'wagr' }) {
  const { t } = useTranslation()
  const toast = useToast()
  const qc = useQueryClient()
  const q = useRankings(studentId)
  const cur = q.data?.find((r) => r.source === source)
  const [rank, setRank] = useState('')
  const [division, setDivision] = useState('')
  const [asOf, setAsOf] = useState(vnToday())
  useEffect(() => {
    if (!q.data) return
    setRank(cur ? String(cur.rank) : '')
    setDivision(cur?.division ?? '')
    setAsOf(cur?.as_of ?? vnToday())
  }, [q.data, cur])
  const save = useMutation({
    mutationFn: async () => {
      const table = supabase!.from('external_rankings')
      const { error } = rank.trim()
        ? await table.upsert({ student_id: studentId, source, rank: Number(rank), division: division.trim() || null, as_of: asOf, updated_at: new Date().toISOString(),
            source_url: cur?.source_url ?? (source === 'wagr' ? 'https://www.wagr.com' : 'https://vgajuniortour.com/#bxh') }, { onConflict: 'student_id,source' })
        : await table.delete().eq('student_id', studentId).eq('source', source)
      if (error) throw error
    },
    onSuccess: () => { toast(t('common.saved')); qc.invalidateQueries({ queryKey: ['student_rankings', studentId] }) },
  })
  return (
    <form className="space-y-2" onSubmit={(e: FormEvent) => { e.preventDefault(); save.mutate() }}>
      <p className="font-semibold">{t(`compete.rankSource.${source}`)}</p>
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4 sm:items-end">
        <Field label={t('externalResults.f.rank')}><Input type="number" min={1} value={rank} onChange={(e) => setRank(e.target.value)} /></Field>
        <Field label={t('externalResults.f.division')}><Input value={division} onChange={(e) => setDivision(e.target.value)} /></Field>
        <Field label={t('compete.rankAsOf')}><Input type="date" required value={asOf} onChange={(e) => setAsOf(e.target.value)} /></Field>
        <Button type="submit" variant="outline" disabled={save.isPending}>{t('common.save')}</Button>
      </div>
      <FormError message={save.isError ? errorMessage(save.error, t) : null} />
    </form>
  )
}
