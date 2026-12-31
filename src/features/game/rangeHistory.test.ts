import { describe, expect, it } from 'vitest'
import { clubName, pct, rangeDays, type RangeRow } from './rangeHistory'

const row = (o: Partial<RangeRow>): RangeRow => ({ d: '2026-12-31', src: 'mevo', b: 'golf', c: 'i7', tg: 100, n: 10, h: 6, ca: 98, t0: 100, t1: 200, dv: 'iPhone', ...o })

describe('rangeDays', () => {
  it('gom theo ngày, mới nhất trước, tỉ lệ vào chỉ tính cú có mục tiêu', () => {
    const L = rangeDays([row({ d: '2026-12-30' }), row({ c: 'pw', tg: 50, n: 20, h: 15, t0: 50, dv: 'iPad' }), row({ c: 'dr', tg: 0, n: 5, h: 0, src: 'cam', t1: 900 })])
    expect(L.map((d) => d.day)).toEqual(['2026-12-31', '2026-12-30'])
    expect(L[0]).toMatchObject({ shots: 25, aimed: 20, hits: 15, sources: ['mevo', 'cam'], devices: ['iPad', 'iPhone'], from: 50, to: 900 })
    expect(L[0].rows.map((r) => r.c)).toEqual(['dr', 'pw'])
  })
  it('tên gậy theo ngôn ngữ', () => {
    expect(clubName('i7', false)).toBe('Sắt 7')
    expect(clubName('i7', true)).toBe('7 iron')
    expect(clubName('w3', true)).toBe('3 wood')
  })
  it('không chia cho 0', () => {
    expect(pct(0, 0)).toBe(0)
    expect(pct(15, 20)).toBe(75)
    expect(rangeDays([])).toEqual([])
  })
})
