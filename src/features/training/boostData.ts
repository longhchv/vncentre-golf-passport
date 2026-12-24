import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { drillForLearner } from './ageDistance'
import { addDays, daysBetween, type BoostPackage, type BoostPlan } from './boost'
import { dateOfWeekday, type AgeLimit, type KeepDrill, type KeepSplit } from './keep'
import { vnToday } from './planner'

const db = () => supabase!

export function useBoostData(studentId: string) {
  const today = vnToday()
  return useQuery({
    queryKey: ['training_boost', studentId, today],
    enabled: Boolean(studentId),
    queryFn: async () => {
      const monday = dateOfWeekday(today, 1)
      const [st, lv, plan, pkgs, split, drills, limits, done, flags, keep, edit] = await Promise.all([
        db().from('students').select('full_name, date_of_birth, birth_year, gender').eq('id', studentId).single(),
        db().rpc('training_current_level', { p_student_id: studentId }),
        db().from('training_boost_plans').select('*').eq('student_id', studentId).maybeSingle(),
        db().from('training_boost_packages').select('*').eq('is_active', true).order('sort_order'),
        db().from('training_keep_split').select('*').eq('is_active', true).order('sort_order'),
        db().from('training_drills').select('id, code, title_vi, title_en, skill, contexts, minutes, level_from, level_to').eq('is_active', true).in('audience', ['all', 'junior']),
        db().from('training_age_limits').select('*').order('sort_order'),
        db().from('training_keep_done').select('day, item_key').eq('student_id', studentId).gte('day', addDays(today, -14)),
        db().from('training_overload_flags').select('flagged_on').eq('student_id', studentId).gte('flagged_on', monday).limit(1),
        db().from('training_keep_plans').select('coach_week_hours').eq('student_id', studentId).maybeSingle(),
        db().rpc('training_keep_can_edit', { p_student_id: studentId }),
      ])
      for (const r of [st, lv, plan, pkgs, split, drills, limits, done, flags, keep]) if (r.error) throw r.error
      const s = st.data as { full_name: string; date_of_birth: string | null; birth_year: number | null; gender: string | null }
      const born = s.date_of_birth ? new Date(s.date_of_birth) : s.birth_year ? new Date(`${s.birth_year}-07-01`) : null
      const age = born ? Math.floor((Date.parse(today) - born.getTime()) / (365.25 * 864e5)) : null
      const p = plan.data as BoostPlan | null
      return {
        today, name: s.full_name, age, level: Number(lv.data ?? 1),
        plan: p && p.status === 'active' && daysBetween(p.event_date, today) <= 7 ? p : null,
        pkgs: pkgs.data as BoostPackage[], split: split.data as KeepSplit[], drills: (drills.data as KeepDrill[]).map((x) => drillForLearner(x, s, today)), limits: limits.data as AgeLimit[],
        done: new Set((done.data as { day: string; item_key: string }[]).map((x) => `${x.day}|${x.item_key}`)),
        overload: (flags.data ?? []).length > 0,
        coachHours: (keep.data as { coach_week_hours: number | null } | null)?.coach_week_hours ?? null,
        canEdit: Boolean(edit.data),
      }
    },
  })
}
