/** Spec 24 · Thẻ thử thách: kiểu dữ liệu và luật đạt thẻ (không gọi máy chủ). */

export interface Part {
  label_vi: string
  label_en?: string
  attempts: number
  target: number
  provisional?: boolean
}
export interface Challenge {
  id: string
  level_number: number | null
  program_code?: string | null
  code: string
  kind: 'level_up' | 'practice'
  area: string
  title_vi: string
  title_en: string
  how_vi: string | null
  parts: Part[]
  verify: 'self' | 'video_or_adult' | 'coach'
  points_rank: number
  points_reward: number
  is_provisional: boolean
  sort_order: number
}
export interface Result {
  id: string
  challenge_id: string
  made: number[]
  /** Từng quả theo thứ tự đánh; null khi phần đó chỉ nhập tổng, hoặc lượt ghi trước 24/12/2026. */
  shots?: (boolean[] | null)[] | null
  video_url: string | null
  status: 'passed' | 'below' | 'pending' | 'approved' | 'rejected'
  submitted_as: 'guardian' | 'student' | 'coach'
  review_note: string | null
  created_at: string
}
export type CardState = 'done' | 'pending' | 'tried' | 'todo'

export function cardState(results: Result[]): CardState {
  if (results.some((r) => r.status === 'passed' || r.status === 'approved')) return 'done'
  if (results.some((r) => r.status === 'pending')) return 'pending'
  return results.length ? 'tried' : 'todo'
}

/** Khớp training_parts_met trên máy chủ. */
export function partsMet(parts: Part[], made: number[]) {
  return made.length === parts.length && parts.every((p, i) => made[i] >= p.target && made[i] <= p.attempts)
}

/** Bài đến chừng này quả thì ghi từng quả; nhiều hơn thì nhập tổng số. */
export const SHOT_MAX = 20
export const hits = (shots: boolean[]) => shots.filter(Boolean).length

/** Bản đang ghi dở (lưu trên máy trong ngày): bỏ nếu khác ngày hoặc không khớp cấu trúc thẻ. */
export interface ShotDraft { day: string; shots: boolean[][]; counts: number[] }
export function parseDraft(raw: string | null, day: string, parts: Part[]): ShotDraft | null {
  if (!raw) return null
  try {
    const d = JSON.parse(raw) as ShotDraft
    const ok = d.day === day && d.shots.length === parts.length && d.counts.length === parts.length
      && parts.every((p, i) => d.shots[i].length <= p.attempts && d.shots[i].every((x) => typeof x === 'boolean')
        && Number.isInteger(d.counts[i]) && d.counts[i] >= 0 && d.counts[i] <= p.attempts)
    return ok ? d : null
  } catch {
    return null
  }
}
