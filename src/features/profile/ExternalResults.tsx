import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ExternalLink, Globe, Medal, Plus, Trash2 } from 'lucide-react'
import { supabase } from '@/lib/supabase'
import { errorMessage } from '@/lib/db'
import { formatDate } from '@/lib/i18nField'
import { Button } from '@/components/ui/button'
import { Badge, Card } from '@/components/ui/card'
import { Dialog } from '@/components/ui/dialog'
import { Checkbox, Field, FormError, Input } from '@/components/ui/form'
import { useToast } from '@/components/ui/toast'
import { parseRounds, summarize, type ExternalResult } from './externalResults'

/**
 * Mục "Thành tích giải ngoài": giải không do VN Centre tổ chức (VGA Junior Tour, HNGA, giải quốc tế…).
 * Tách khỏi SNAG Golf League: không tính điểm, BXH hay handicap. Chỉ ghi thứ hạng khi lọt top 10, ngoài ra ghi "Tham dự".
 * `editable`: chỉ trang học viên của admin (RLS chặn người khác).
 */
export function ExternalResults({ studentId, editable = false }: { studentId: string; editable?: boolean }) {
  const { t, i18n } = useTranslation()
  const qc = useQueryClient()
  const toast = useToast()
  const [adding, setAdding] = useState(false)
  const [removing, setRemoving] = useState<ExternalResult | null>(null)
  const key = ['external_results', studentId]
  const q = useQuery({
    queryKey: key,
    enabled: Boolean(studentId),
    retry: false,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('external_results_list', { p_student_id: studentId })
      if (error) throw error
      return (data ?? []) as ExternalResult[]
    },
  })
  const remove = useMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase!.from('external_results').delete().eq('id', id)
      if (error) throw error
    },
    onSuccess: () => {
      setRemoving(null)
      toast(t('common.saved'))
      qc.invalidateQueries({ queryKey: key })
    },
  })
  const list = q.data ?? []
  if (!list.length && !editable) return null
  const sum = summarize(list)

  return (
    <Card className="w-full space-y-3 p-4 text-left">
      <div className="flex items-start gap-3">
        <Medal className="mt-0.5 h-6 w-6 shrink-0 text-bronze" aria-hidden />
        <div className="min-w-0 flex-1">
          <h2 className="text-lg font-bold">{t('externalResults.title')}</h2>
          <p className="text-sm text-navy/65">{list.length ? t('externalResults.summary', { ...sum }) : t('externalResults.empty')}</p>
        </div>
        {editable && (
          <Button size="sm" variant="outline" onClick={() => setAdding(true)}>
            <Plus className="h-4 w-4" aria-hidden /> {t('externalResults.add')}
          </Button>
        )}
      </div>
      {list.length > 0 && (
        <ul className="divide-y divide-navy/10">
          {list.map((r) => (
            <li key={r.id} className="flex items-start justify-between gap-3 py-2.5">
              <div className="min-w-0">
                <p className="font-semibold">{r.event_name}</p>
                <p className="flex flex-wrap items-center gap-x-1.5 text-sm text-navy/70">
                  {[r.played_on ? formatDate(r.played_on, i18n.language) : String(r.year), r.division,
                    r.strokes && r.rank != null && r.rank <= 10 ? t('externalResults.strokes', { n: r.strokes }) : null].filter(Boolean).join(' · ')}
                  {r.is_international && <Badge className="text-xs"><Globe className="mr-1 inline h-3 w-3" aria-hidden />{t('externalResults.international')}</Badge>}
                </p>
                {r.rounds && r.rounds.length > 0 && (
                  <p className="flex flex-wrap gap-1.5 py-1">
                    {r.rounds.map((g, i) => (
                      <span key={i} className="rounded-lg bg-navy/5 px-2 py-0.5 text-sm">
                        {t('externalResults.round', { n: i + 1 })} <b className="tabular-nums">{g}</b>
                      </span>
                    ))}
                  </p>
                )}
                {r.source_name && (r.source_url ? (
                  <a href={r.source_url} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1 text-xs text-bronze">
                    {r.source_name} <ExternalLink className="h-3 w-3" aria-hidden />
                  </a>
                ) : <p className="text-xs text-navy/55">{r.source_name}</p>)}
              </div>
              <div className="flex shrink-0 items-center gap-2">
                <p className={`text-right ${r.award || (r.rank != null && r.rank <= 3) ? 'font-bold text-brown' : 'font-semibold text-navy/70'}`}>
                  {r.award ?? (r.rank != null && r.rank <= 10 ? t('externalResults.rank', { n: r.rank }) : t('externalResults.joined'))}
                </p>
                {editable && (
                  <Button size="sm" variant="ghost" aria-label={t('externalResults.remove')} onClick={() => setRemoving(r)}>
                    <Trash2 className="h-4 w-4" />
                  </Button>
                )}
              </div>
            </li>
          ))}
        </ul>
      )}
      {editable && <AddDialog studentId={studentId} open={adding} onClose={() => setAdding(false)} onSaved={() => qc.invalidateQueries({ queryKey: key })} />}
      <Dialog open={removing !== null} onClose={() => setRemoving(null)} title={t('externalResults.removeTitle')}>
        <div className="space-y-3">
          <p>{removing?.event_name}</p>
          <FormError message={remove.isError ? errorMessage(remove.error, t) : null} />
          <Button size="full" disabled={remove.isPending} onClick={() => removing && remove.mutate(removing.id)}>{t('externalResults.remove')}</Button>
        </div>
      </Dialog>
    </Card>
  )
}

const EMPTY = { year: '', played_on: '', event_name: '', division: '', rank: '', award: '', strokes: '', rounds: '', source_name: '', source_url: '', is_international: false }

function AddDialog({ studentId, open, onClose, onSaved }: { studentId: string; open: boolean; onClose: () => void; onSaved: () => void }) {
  const { t } = useTranslation()
  const toast = useToast()
  const [f, setF] = useState(EMPTY)
  const save = useMutation({
    mutationFn: async () => {
      const s = (v: string) => v.trim() || null
      const rounds = parseRounds(f.rounds)
      if (rounds === undefined) throw new Error(t('externalResults.roundsInvalid'))
      const { error } = await supabase!.from('external_results').insert({
        student_id: studentId,
        year: f.played_on ? Number(f.played_on.slice(0, 4)) : Number(f.year),
        played_on: s(f.played_on),
        event_name: f.event_name.trim(),
        division: s(f.division),
        rank: f.rank ? Number(f.rank) : null,
        award: s(f.award),
        strokes: f.strokes ? Number(f.strokes) : (rounds?.reduce((a, x) => a + x, 0) ?? null),
        rounds,
        source_name: s(f.source_name),
        source_url: s(f.source_url),
        is_international: f.is_international,
      })
      if (error) throw error
    },
    onSuccess: () => {
      toast(t('common.saved'))
      setF(EMPTY)
      onSaved()
      onClose()
    },
  })
  const field = (k: Exclude<keyof typeof EMPTY, 'is_international'>, type = 'text', required = false) => (
    <Field label={`${t(`externalResults.f.${k}`)}${required ? ' *' : ''}`}>
      <Input type={type} min={type === 'number' ? 1 : undefined} required={required} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  )
  return (
    <Dialog open={open} onClose={onClose} title={t('externalResults.add')}>
      <form className="space-y-3" onSubmit={(e: FormEvent) => { e.preventDefault(); save.mutate() }}>
        {field('event_name', 'text', true)}
        <div className="grid gap-3 sm:grid-cols-2">
          {field('played_on', 'date')}
          {field('year', 'number', !f.played_on)}
          {field('division')}
          {field('rank', 'number')}
          {field('rounds')}
          {field('strokes', 'number')}
          {field('award')}
          {field('source_name')}
          {field('source_url', 'url')}
        </div>
        <Checkbox label={t('externalResults.f.is_international')} checked={f.is_international} onChange={(e) => setF({ ...f, is_international: e.target.checked })} />
        <FormError message={save.isError ? errorMessage(save.error, t) : null} />
        <Button type="submit" size="full" disabled={save.isPending}>{t('common.save')}</Button>
      </form>
    </Dialog>
  )
}
