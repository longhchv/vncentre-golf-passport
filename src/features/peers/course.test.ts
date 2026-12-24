import { describe, expect, it } from 'vitest'
import { courseFor, focusOf } from './course'
import type { Benchmark, HoleRow } from '@/features/training/stats'

describe('đường ra sân', () => {
  it('sân vừa sức = driver × 28, không quá sân thi đấu của tuổi', () => {
    expect(courseFor('male', 10, 100)).toEqual({ age: 5200, own: 2800, own9: 1400 })
    expect(courseFor('male', 10, 250).own).toBe(5200)
    expect(courseFor('female', 10, null)).toEqual({ age: 4600, own: null, own9: null })
  })
  it('gậy thiếu nhiều nhất lên đầu, mỗi nhóm một gậy', () => {
    const f = focusOf('male', 10.3, { dr: 120, '3w': 80, '7i': 85, pw: 90 }, [], [], null)
    expect(f.map((x) => x.kind === 'club' && x.club)).toEqual(['3w', '7i'])
    expect(focusOf('male', 10.3, { dr: 150 }, [], [], null)).toEqual([])
  })
  it('putt nhiều hơn mốc handicap thì nhắc; chưa có handicap thì không so', () => {
    const marks: Benchmark[] = [{ stat: 'putts_per_18', mode: 'linear', hcp: 10, value: 35 }, { stat: 'putts_per_18', mode: 'linear', hcp: 20, value: 40 }]
    const holes: HoleRow[] = Array.from({ length: 18 }, (_, i) => ({ hole_no: i + 1, par: 4, strokes: 6, fairway: null, gir: null, putts: 3 }))
    expect(focusOf('male', 10.3, {}, [{ holes }], marks, 20)).toEqual([{ kind: 'stat', stat: 'putts_per_18', value: 54, goal: 40 }])
    expect(focusOf('male', 10.3, {}, [{ holes }], marks, null)).toEqual([])
  })
})
