import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { cardState, type Result } from '@/features/training/junior'
import { vnToday } from '@/features/training/planner'
import type { ExternalResult } from '@/features/profile/externalResults'
import type { UpcomingEvent } from './events'

const db = () => supabase!

export function useUpcomingEvents() {
  return useQuery({
    queryKey: ['upcoming_events'],
    staleTime: 30 * 60_000,
    queryFn: async () => {
      const { data, error } = await db().rpc('upcoming_events')
      if (error) throw error
      return (data ?? []) as UpcomingEvent[]
    },
  })
}

export interface CompeteStudent { name: string; birthYear: number | null }
export function useCompeteStudent(studentId: string) {
  return useQuery({
    queryKey: ['compete_student', studentId],
    enabled: Boolean(studentId),
    queryFn: async (): Promise<CompeteStudent> => {
      const { data, error } = await db().from('students').select('full_name, date_of_birth, birth_year').eq('id', studentId).single()
      if (error) throw error
      const s = data as { full_name: string; date_of_birth: string | null; birth_year: number | null }
      return { name: s.full_name, birthYear: s.date_of_birth ? Number(s.date_of_birth.slice(0, 4)) : s.birth_year }
    },
  })
}

export interface NextEvent { event_name: string; event_date: string; course_name: string | null }
/** Giải đang chuẩn bị = kế hoạch Tăng tốc trước giải còn hiệu lực và chưa qua ngày thi. */
export function useNextEvent(studentId: string) {
  return useQuery({
    queryKey: ['training_boost', studentId, 'next'],
    enabled: Boolean(studentId),
    queryFn: async () => {
      const { data, error } = await db().from('training_boost_plans').select('event_name, event_date, course_name')
        .eq('student_id', studentId).eq('status', 'active').gte('event_date', vnToday()).maybeSingle()
      if (error) throw error
      return data as NextEvent | null
    },
  })
}

export function useExternalResults(studentId: string) {
  return useQuery({
    queryKey: ['external_results', studentId],
    enabled: Boolean(studentId),
    retry: false,
    queryFn: async () => {
      const { data, error } = await db().rpc('external_results_list', { p_student_id: studentId })
      if (error) throw error
      return (data ?? []) as ExternalResult[]
    },
  })
}

/** Tóm tắt tập luyện của một bạn: level, số thẻ đã đạt ở level này, thẻ nên làm tiếp. */
export function useTrainingBrief(studentId: string, enabled: boolean) {
  return useQuery({
    queryKey: ['training_jr_results', studentId, 'brief'],
    enabled: enabled && Boolean(studentId),
    retry: false,
    queryFn: async () => {
      const lv = await db().rpc('training_current_level', { p_student_id: studentId })
      if (lv.error) throw lv.error
      const level = Number(lv.data ?? 1)
      const [c, r] = await Promise.all([
        db().from('training_challenges').select('id, title_vi, title_en, verify').eq('is_active', true).eq('kind', 'level_up').eq('level_number', level).order('sort_order'),
        db().from('training_challenge_results').select('id, challenge_id, status').eq('student_id', studentId).limit(500),
      ])
      if (c.error) throw c.error
      if (r.error) throw r.error
      const cards = c.data as { id: string; title_vi: string; title_en: string | null; verify: string }[]
      const results = r.data as Result[]
      const state = (id: string) => cardState(results.filter((x) => x.challenge_id === id))
      return {
        level,
        total: cards.length,
        done: cards.filter((x) => state(x.id) === 'done').length,
        next: cards.find((x) => x.verify !== 'coach' && ['todo', 'tried'].includes(state(x.id))) ?? null,
      }
    },
  })
}

export interface ScheduleEntry { id: string; event_name: string; event_date: string; place: string | null; goal_score: number | null; goal_rank: number | null; goal_note: string | null }
/** Lịch thi đấu riêng của bạn: các giải gia đình đã chọn, kèm mục tiêu. */
export function useSchedule(studentId: string) {
  return useQuery({
    queryKey: ['compete_schedule', studentId],
    enabled: Boolean(studentId),
    retry: false,
    queryFn: async () => {
      const { data, error } = await db().from('compete_schedule').select('id, event_name, event_date, place, goal_score, goal_rank, goal_note')
        .eq('student_id', studentId).gte('event_date', vnToday()).order('event_date')
      if (error) throw error
      return data as ScheduleEntry[]
    },
  })
}
export type ScheduleInput = Omit<ScheduleEntry, 'id'>
export function useScheduleActions(studentId: string) {
  const qc = useQueryClient()
  const onSuccess = () => qc.invalidateQueries({ queryKey: ['compete_schedule', studentId] })
  const set = useMutation({
    mutationFn: async (v: ScheduleInput) => {
      const { error } = await db().rpc('compete_schedule_set', {
        p_student_id: studentId, p_event_name: v.event_name.slice(0, 160), p_event_date: v.event_date, p_place: v.place,
        p_goal_score: v.goal_score, p_goal_rank: v.goal_rank, p_goal_note: v.goal_note,
      })
      if (error) throw error
    },
    onSuccess,
  })
  const remove = useMutation({
    mutationFn: async (id: string) => { const { error } = await db().rpc('compete_schedule_remove', { p_id: id }); if (error) throw error },
    onSuccess,
  })
  return { set, remove }
}
