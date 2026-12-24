export interface ExternalResult {
  id: string
  year: number
  played_on: string | null
  event_name: string
  division: string | null
  is_international: boolean
  rank: number | null
  award: string | null
  strokes: number | null
  /** Số gậy từng vòng theo thứ tự */
  rounds?: number[] | null
  source_name: string | null
  source_url: string | null
}

export function summarize(list: Pick<ExternalResult, 'rank'>[]) {
  return {
    total: list.length,
    wins: list.filter((r) => r.rank === 1).length,
    top3: list.filter((r) => r.rank != null && r.rank <= 3).length,
  }
}

/** "83, 77" → [83, 77]; rỗng → null; sai định dạng → undefined. */
export function parseRounds(text: string): number[] | null | undefined {
  const parts = text.split(/[\s,;/-]+/).filter(Boolean)
  if (!parts.length) return null
  const n = parts.map(Number)
  return n.length <= 6 && n.every((x) => Number.isInteger(x) && x >= 18 && x <= 250) ? n : undefined
}
