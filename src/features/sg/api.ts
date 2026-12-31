import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import type { Hole } from './engine'

export interface SgRound { id: string; played_on: string; course: string; tee: string; kind: 'practice' | 'tournament'; holes: Hole[]; note: string | null }
export interface SgHome { access: 'edit' | 'view'; name: string; level: number | null; target_hcp: number | null; rounds: SgRound[] }

/** null = không được dùng, hoặc máy chủ chưa có hàm → giao diện ẩn hẳn mục Phân tích thành tích. */
export function useSgHome(studentId: string) {
  return useQuery({
    queryKey: ['sg_home', studentId],
    enabled: Boolean(studentId),
    retry: false,
    staleTime: 60_000,
    queryFn: async () => {
      const { data, error } = await supabase!.rpc('sg_home', { p_student_id: studentId })
      if (error && error.code === 'PGRST202') return null
      if (error) throw error
      return data as SgHome | null
    },
  })
}

export function useSgActions(studentId: string) {
  const qc = useQueryClient()
  const onSuccess = () => qc.invalidateQueries({ queryKey: ['sg_home', studentId] })
  const call = async (fn: string, args: Record<string, unknown>) => {
    const { error } = await supabase!.rpc(fn, args)
    if (error) throw error
  }
  return {
    save: useMutation({ mutationFn: (r: SgRound) => call('sg_round_save', { p_student_id: studentId, p_round: r }), onSuccess }),
    remove: useMutation({ mutationFn: (id: string) => call('sg_round_delete', { p_round_id: id }), onSuccess }),
    goal: useMutation({ mutationFn: (hcp: number) => call('sg_goal_set', { p_student_id: studentId, p_target: hcp }), onSuccess }),
  }
}
