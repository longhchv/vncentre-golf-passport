/**
 * Đơn vị khoảng cách trong mục Tập luyện (anh Long, 24/12/2026): mặc định yard, ai cần thì đổi sang mét.
 * Dữ liệu trong kho giữ nguyên yard / feet; chỉ đổi lúc hiển thị. Cự ly ngắn quanh lỗ vẫn ghi feet khi để yard.
 * Lựa chọn nhớ trên máy, áp dụng cho mọi màn hình Tập luyện.
 */
import { useSyncExternalStore } from 'react'
import { useLang } from '@/lib/i18nField'

export type Unit = 'yard' | 'metre'
const KEY = 'gp-unit'
const listeners = new Set<() => void>()
let current: Unit = (() => { try { return localStorage.getItem(KEY) === 'metre' ? 'metre' : 'yard' } catch { return 'yard' } })()

export function setUnit(u: Unit) {
  current = u
  try { localStorage.setItem(KEY, u) } catch { /* không có bộ nhớ: chỉ nhớ trong phiên */ }
  listeners.forEach((f) => f())
}
const subscribe = (f: () => void) => { listeners.add(f); return () => { listeners.delete(f) } }
export const useUnit = () => useSyncExternalStore(subscribe, () => current, () => 'yard' as Unit)

/** Mét, làm tròn cho dễ đo trên sân: từ 40 m theo bước 5, 10–40 theo 1, 3–10 theo 0,5, dưới 3 theo 0,1. */
export function toMetres(n: number, per: number) {
  const m = n * per
  const step = m >= 40 ? 5 : m >= 10 ? 1 : m >= 3 ? 0.5 : 0.1
  return Math.round(Math.round(m / step) * step * 10) / 10
}

const NUM = String.raw`\d+(?:[.,]\d+)?`
const SEP = String.raw`\s*(?:[–×-]|,\s*(?:và|and|or|hoặc)?|và|and|or|hoặc|to|đến)\s*`
/** Một số hoặc dãy số ("20–25", "100, 125, 150", "2, 4 và 6") đứng trước đơn vị. Bỏ qua tử/mẫu số như 22/50. */
const DIST = new RegExp(String.raw`(?<![\d/.,])((?:${NUM}${SEP})*${NUM})([ -]?)(yards?|yds?|y|ft|feet|foot|metres?|meters?|mét|m)(?![\p{L}\p{N}])`, 'giu')

/** Đổi các khoảng cách trong một câu. `metresAreYards`: bài trong thư viện viết bằng mét được coi là cùng số yard. */
export function showDistances(text: string, unit: Unit, lang: 'vi' | 'en', metresAreYards = false): string {
  // "5 ft (1,5 m)", "5 ft (1.5 m)": phần chú thích thừa khi đã có lựa chọn đơn vị
  const s = text.replace(/(\d ?(?:ft|feet|y)) \((?:khoảng |about )?[\d.,]+ m\)/giu, '$1')
  return s.replace(DIST, (all, nums: string, gap: string, u: string) => {
    const k = u.toLowerCase()
    const isMetre = k.startsWith('m')
    if (isMetre && !metresAreYards) return all
    const isYard = isMetre || k.startsWith('y')
    if (unit === 'yard') return isYard ? `${nums}${gap || ' '}${lang === 'en' && !gap.includes('-') && !/^[1]$/.test(nums) ? 'yards' : 'yard'}` : all
    const conv = nums.replace(/\d+(?:[.,]\d+)?/g, (n) => {
      const v = String(toMetres(Number(n.replace(',', '.')), isYard ? 0.9144 : 0.3048))
      return lang === 'vi' ? v.replace('.', ',') : v
    })
    return `${conv}${gap || ' '}m`
  })
}

const FIELDS = ['title_vi', 'title_en', 'how_vi', 'goal_vi', 'easier_vi', 'harder_vi', 'safety_vi'] as const

/** Hàm đổi đơn vị theo lựa chọn hiện tại: cho một câu, hoặc cho cả thẻ / bài tập. */
export function useDistances() {
  const unit = useUnit()
  const lang = useLang()
  const text = (s: string, metresAreYards = false) => showDistances(s, unit, lang, metresAreYards)
  const item = <T extends object>(row: T, metresAreYards = false): T => {
    const r = { ...row } as Record<string, unknown>
    for (const f of FIELDS) if (typeof r[f] === 'string') r[f] = text(r[f] as string, metresAreYards)
    if (Array.isArray(r.steps)) r.steps = (r.steps as string[]).map((s) => text(s, metresAreYards))
    if (Array.isArray(r.parts)) r.parts = (r.parts as { label_vi: string }[]).map((p) => ({ ...p, label_vi: text(p.label_vi) }))
    return r as T
  }
  return { unit, text, item }
}
