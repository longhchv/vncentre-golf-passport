import { describe, expect, it } from 'vitest'
import { calcHole, holeDone, type Hole, type Pt } from './engine'
import { clubStats, fillFromPin, shotYards, yards } from './gps'

// Đi thẳng hướng bắc: 1 độ vĩ = 111.195 m
const at = (yd: number): Pt => ({ y: 21 + (yd * 0.9144) / 111195, x: 105.8, e: 4 })
const hole = (h: Partial<Hole> = {}): Hole => ({ par: 4, len: null, pos: [{ lie: 'F', d: null, g: at(210), c: '7i' }], onGreen: true, fp: 20, putts: 2, g: at(0), c: 'Driver', gg: at(355), pin: at(362), ...h })

describe('Đo GPS', () => {
  it('khoảng cách hai điểm, cả hướng bắc lẫn hướng đông', () => {
    expect(yards(at(0), at(210))).toBeCloseTo(210, 0)
    expect(yards({ y: 21, x: 105.8, e: 0 }, { y: 21, x: 105.801, e: 0 }) * 0.9144).toBeCloseTo(103.8, 0)
  })
  it('độ dài từng cú và chấm cờ tự điền cự ly còn lại', () => {
    const h = fillFromPin(hole())
    expect([shotYards(h, 0), shotYards(h, 1)]).toEqual([210, 145])
    expect([h.len, h.pos[0].d]).toEqual([362, 152])
    expect(holeDone(h)).toBe(true)
    expect(calcHole(h).strokes).toBe(4)
  })
  it('giữ số gõ tay; chấm lại cờ thì số tự điền đổi theo', () => {
    const h = fillFromPin(hole({ len: 370, pos: [{ lie: 'F', d: 155, g: at(210) }, { lie: 'R', d: null, g: at(340) }] }))
    expect([h.len, h.pos[0].d, h.pos[1].d]).toEqual([370, 155, 22])
    expect(fillFromPin({ ...h, pin: at(365) }).pos.map((p) => p.d)).toEqual([155, 25])
  })
  it('chưa chấm cờ thì để trống, không đoán', () => {
    const h = fillFromPin(hole({ pin: undefined }))
    expect([h.len, h.pos[0].d]).toEqual([null, null])
  })
  it('mất bóng đánh lại từ tee: cú sau đo từ tee, cú mất không có độ dài', () => {
    const h = fillFromPin(hole({ pos: [{ lie: 'T', d: null, pen: 1 }, { lie: 'F', d: null, g: at(200) }] }))
    expect([shotYards(h, 0), shotYards(h, 1)]).toEqual([null, 200])
    expect(h.pos[0].d).toBe(362)
  })
  it('cự ly từng gậy bỏ cú bị phạt', () => {
    const pen = hole({ pos: [{ lie: 'R', d: null, g: at(90), pen: 1 }] })
    expect(clubStats([hole(), hole({ pos: [{ lie: 'F', d: null, g: at(190) }] }), pen])).toEqual([{ club: 'Driver', n: 2, avg: 200, max: 210 }, { club: '7i', n: 1, avg: 145, max: 145 }])
  })
})
