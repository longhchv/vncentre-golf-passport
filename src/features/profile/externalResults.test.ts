import { expect, it } from 'vitest'
import { parseRounds, summarize } from './externalResults'

it('đếm giải, hạng nhất, top 3; bỏ qua giải chưa có hạng', () => {
  expect(summarize([{ rank: 1 }, { rank: 3 }, { rank: 9 }, { rank: null }])).toEqual({ total: 4, wins: 1, top3: 2 })
})

it('đọc điểm từng vòng', () => {
  expect(parseRounds('83, 77')).toEqual([83, 77])
  expect(parseRounds(' ')).toBeNull()
  expect(parseRounds('83, abc')).toBeUndefined()
})
