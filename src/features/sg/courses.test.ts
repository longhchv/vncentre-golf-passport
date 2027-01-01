import { describe, expect, it } from 'vitest'
import { COURSE_CARDS } from './courses'

const sum = (a: number[]) => a.reduce((x, y) => x + y, 0)
// OUT, IN in trên thẻ
const PRINTED: Record<string, Record<string, [number, number]>> = {
  'anfarm-2027': { Black: [3475, 3518], Blue: [3115, 3165], White: [2967, 2943], Red: [2550, 2553], Orange: [2192, 2220], Green: [1995, 2003] },
}

describe('Thẻ điểm có sẵn', () => {
  it('đủ 18 hố, cộng khớp OUT và IN in trên thẻ', () => {
    for (const c of COURSE_CARDS) {
      expect(c.par).toHaveLength(18)
      expect(c.par.every((p) => p >= 3 && p <= 5)).toBe(true)
      for (const x of c.tees) {
        expect(x.len).toHaveLength(18)
        expect([sum(x.len.slice(0, 9)), sum(x.len.slice(9))]).toEqual(PRINTED[c.id][x.tee])
      }
    }
  })
})
