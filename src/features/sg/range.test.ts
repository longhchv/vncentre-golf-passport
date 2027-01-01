import { describe, expect, it } from 'vitest'
import type { RangeRow } from '@/features/game/rangeHistory'
import type { Hole } from './engine'
import { rangePlan } from './plan'
import { clubLines } from './range'

const day = '2027-01-01'
const row = (c: string, ca: number, o: Partial<RangeRow> = {}): RangeRow => ({ d: '2026-12-30', src: 'mevo', b: 'golf', c, tg: 0, n: 5, h: 0, ca, t0: null, t1: null, dv: null, ...o })
const bag = [row('sw', 60), row('pw', 85), row('i9', 97), row('i7', 118), row('h5', 135), row('dr', 172)]
const f = (...b: string[]) => b.map((band) => ({ band, n: 5, perShot: -0.3 })) as Parameters<typeof rangePlan>[1]

describe('Nối Driving Range', () => {
  it('chưa có số: bài đo cự ly, tự đếm số quả hôm nay', () => {
    const p = rangePlan([row('i7', 120, { d: day, n: 3 }), row('i7', 118, { d: day, tg: 120, n: 2 }), row('dr', 150, { d: day, src: 'coach' })], [], day)
    expect(p.mode).toBe('measure')
    expect(p.items.find((x) => x.club === 'i7')).toMatchObject({ n: 5, balls: 5 })
    expect(p.items.find((x) => x.club === 'dr')!.n).toBe(0)
  })
  it('biết cự ly, chưa có vòng: mục tiêu đúng cự ly của mình', () => {
    expect(rangePlan(bag, [], day)).toMatchObject({ mode: 'aim', items: [{ club: 'sw', tg: 60 }, { club: 'i9', tg: 95 }, { club: 'i7', tg: 120 }, { club: 'dr', tg: 170 }] })
  })
  it('có vòng: theo nhóm mất gậy, bỏ putt và cát, không giao mục tiêu quá tầm', () => {
    const p = rangePlan([...bag, row('i7', 121, { d: day, tg: 125, n: 10, h: 6 })], f('p2', 'a1', 'gS', 's3'), day)
    expect(p.bands).toEqual(['a1', 's3'])
    expect(p.items.map((x) => [x.club, x.tg])).toEqual([['i7', 110], ['i7', 125], ['h5', 140], ['sw', 40], ['sw', 60]])
    expect(p.items[1]).toMatchObject({ n: 10, hits: 6 })
    expect(rangePlan(bag, f('a2'), day).mode).toBe('aim')
  })
  it('chưa đo gậy nào vẫn giao được cú ngắn', () => {
    expect(rangePlan([], f('s3'), day).items[0]).toMatchObject({ club: null, tg: 40 })
  })
  it('bảng gậy: carry sân tập cạnh cự ly trên sân', () => {
    const at = (m: number) => ({ y: 21 + m / 111195, x: 105.8, e: 4 })
    const h: Hole = { par: 4, len: 300, pos: [{ lie: 'F', d: 100, g: at(183) }], onGreen: null, fp: null, putts: 2, g: at(0), c: 'Driver' }
    const L = clubLines([h], [...bag, row('dr', 180, { n: 15 }), row('i8', 110, { d: '2026-08-01' })], day)
    expect(L[0]).toMatchObject({ club: 'Driver', range: 178, rangeN: 20, course: 200, courseN: 1 })
    expect(L.some((x) => x.club === '8i')).toBe(false)
  })
})
