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
