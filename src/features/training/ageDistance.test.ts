import { describe, expect, it } from 'vitest'
import { ageOn, ageYards, forLearner } from './ageDistance'

const TEE = [100, 100, 120, 130, 140, 150, 170, 180, 200, 230, 250]
const APR = [50, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160]
const PIT = [30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130]
const row = (area: string, base: number[], age: number, g: string | null) => base.map((b, i) => ageYards(area, 10 + i, b, age, g))

describe('khoảng cách theo tuổi', () => {
  it('nam 10 tuổi, level 17: vừa sức thay cho 180 / 130 / 100', () => {
    expect([ageYards('tee', 17, 180, 10, 'male'), ageYards('approach', 17, 130, 10, 'male'), ageYards('pitch', 17, 100, 10, 'male')]).toEqual([150, 95, 70])
  })
  it('không vượt bảng gốc, tăng theo level và theo tuổi', () => {
    for (const [area, base] of [['tee', TEE], ['approach', APR], ['pitch', PIT]] as const)
      for (const g of ['male', 'female', null])
        for (let age = 5; age <= 17; age++) {
          const r = row(area, base as number[], age, g)
          r.forEach((v, i) => { expect(v).toBeLessThanOrEqual(base[i]); if (i) expect(v).toBeGreaterThanOrEqual(r[i - 1]) })
          if (age > 5) row(area, base as number[], age - 1, g).forEach((v, i) => expect(v).toBeLessThanOrEqual(r[i]))
        }
  })
  it('người lớn và chưa có ngày sinh giữ bảng gốc', () => {
    expect(row('tee', TEE, 18, 'male')).toEqual(TEE)
    expect(ageYards('tee', 17, 180, null)).toBe(180)
  })
  it('tính tuổi đúng ngày sinh nhật', () => {
    expect(ageOn('2016-08-04', '2026-08-03')).toBe(9)
    expect(ageOn('2016-08-04', '2026-08-04')).toBe(10)
  })
  it('đổi số trong nhãn tiếng Việt và tiếng Anh, giữ chỉ tiêu; không đụng thẻ khác', () => {
    const c = (area: string, label_vi: string) => ({ area, level_number: 17, parts: [{ label_vi, attempts: 5, target: 4 }] })
    const who = { date_of_birth: '2016-08-04', gender: 'male' }
    expect(forLearner(c('tee', 'Đi xa từ 180 y'), who, '2026-12-24')).toMatchObject({ parts: [{ label_vi: 'Đi xa từ 150 y', target: 4 }], adjusted: { age: 10, base: 180 } })
    expect(forLearner(c('approach', 'From 130 y or more'), who, '2026-12-24').parts[0].label_vi).toBe('From 95 y or more')
    expect(forLearner(c('chip', 'Từ 10 y, dừng trong 3 ft'), who, '2026-12-24').parts[0].label_vi).toBe('Từ 10 y, dừng trong 3 ft')
  })
})
