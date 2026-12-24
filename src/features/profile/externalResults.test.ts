import { expect, it } from 'vitest'
import { summarize } from './externalResults'

it('đếm giải, hạng nhất, top 3; bỏ qua giải chưa có hạng', () => {
  expect(summarize([{ rank: 1 }, { rank: 3 }, { rank: 9 }, { rank: null }])).toEqual({ total: 4, wins: 1, top3: 2 })
})
