import { describe, expect, it } from 'vitest'
import { aggregate, calcHole, calcRound, defaultTarget, expected, holeDone, insights, target, type Hole } from './engine'

const hole = (h: Partial<Hole>): Hole => ({ par: 4, len: 400, pos: [], onGreen: true, fp: 20, putts: 2, ...h })
const std = hole({ pos: [{ lie: 'F', d: 160 }] })

describe('Strokes Gained', () => {
  it('tra bảng Broadie 2011 và nội suy', () => {
    expect(expected('F', 160)).toBeCloseTo(2.98)
    expect(expected('T', 400)).toBeCloseTo(3.99)
    expect(expected('F', 150)).toBeCloseTo(2.945)
    expect(expected('T', 90)).toBeCloseTo(2.77)
    expect(expected('T', 620)).toBeCloseTo(4.85)
    expect(expected('G', 8)).toBeCloseTo(1.5)
    expect(expected('G', 33)).toBeCloseTo(2.0, 1)
  })
  it('160 yard fairway vào 20 ft = +0,11; tổng hố = kỳ vọng từ tee − số gậy', () => {
    const c = calcHole(std)
    expect(c.shots[1].sg).toBeCloseTo(0.11)
    expect([c.strokes, c.stats.gir, c.stats.firHit]).toEqual([4, 1, 1])
    expect(c.sg.total).toBeCloseTo(3.99 - 4)
  })
  it('mất bóng từ tee: cú đầu mất đúng 2 gậy', () => {
    const c = calcHole(hole({ len: 380, pos: [{ lie: 'T', d: 380, pen: 1 }, { lie: 'F', d: 140 }], fp: 15 }))
    expect(c.strokes).toBe(6)
    expect(c.shots[0].sg).toBeCloseTo(-2)
    expect(c.sg.total).toBeCloseTo(3.96 - 6)
    expect(c.stats.firHit).toBe(0)
  })
  it('vào lỗ từ ngoài green', () => {
    const c = calcHole(hole({ len: 350, pos: [{ lie: 'F', d: 120 }, { lie: 'R', d: 12 }], onGreen: false, fp: null, putts: 0 }))
    expect(c.strokes).toBe(3)
    expect(c.sg.total).toBeCloseTo(expected('T', 350) - 3, 1)
  })
  it('bỏ hố chưa xong và quy về 18 hố', () => {
    expect(holeDone(hole({ fp: null }))).toBe(false)
    expect(holeDone(hole({ pos: [{ lie: 'F', d: null }] }))).toBe(false)
    const r = calcRound([std, hole({ par: 3, len: 200, pos: [{ lie: 'R', d: 30 }], fp: 4, putts: 1 }), hole({ len: null })])
    expect([r.played, r.strokes, r.par]).toEqual([2, 7, 7])
    expect(r.per18.total).toBeCloseTo(r.sg.total * 9)
    expect(aggregate([r]).score18).toBe(63)
  })
  it('mốc theo handicap và level', () => {
    expect(target(0).total).toBeCloseTo(-5.4)
    expect(target(12).long).toBeCloseTo(-10.06)
    expect(target(38).long).toBeCloseTo(-26.32)
    expect([defaultTarget(17), defaultTarget(1), defaultTarget(20)]).toEqual([10, 38, 5])
  })
  it('việc nên tập lấy từ mảng dưới mốc nhiều nhất', () => {
    const r = calcRound(Array.from({ length: 9 }, () => ({ ...std, putts: 3 })))
    const i = insights(aggregate([r]), target(10))
    expect(i.focus[0]).toMatchObject({ band: 'p1', n: 9 })
    expect(i.best.area).not.toBe('putt')
  })
})
