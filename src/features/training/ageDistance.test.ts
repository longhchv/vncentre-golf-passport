import { describe, expect, it } from 'vitest'
import { showDistances } from './units'
import { ageOn, ageYards, drillForLearner, forLearner, withCarry } from './ageDistance'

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
  it('bài trong thư viện: đổi khoảng cách, giữ số bóng; người lớn giữ nguyên', () => {
    const d = { code: 'routine', title_vi: 'Bài range 100–125–150 y', steps: ['10 bóng tới 100 y, 10 bóng tới 125 y, 10 bóng tới 150 y.', '15 bóng tiếp theo đổi mục tiêu.'] }
    const kid = drillForLearner(d, { date_of_birth: '2016-08-04', gender: 'male' }, '2026-12-24')
    expect(kid.title_vi).toBe('Bài range 75–95–110 y')
    expect(kid.steps).toEqual(['10 bóng tới 75 y, 10 bóng tới 95 y, 10 bóng tới 110 y.', '15 bóng tiếp theo đổi mục tiêu.'])
    expect(drillForLearner(d, { date_of_birth: '1989-02-02' }, '2026-12-24')).toBe(d)
    expect(drillForLearner(d, null, '2026-12-24')).toBe(d)
  })
  it('tee shot ghi total và carry = total − 20 yard, theo cả yard và mét', () => {
    const c = (area: string, label_vi: string) => ({ area, level_number: 17, parts: [{ label_vi, attempts: 5, target: 4 }] })
    const who = { date_of_birth: '2016-08-04', gender: 'male' }
    const label = withCarry(forLearner(c('tee', 'Đi xa từ 180 y'), who, '2026-12-24'), 'vi').parts[0].label_vi
    expect(showDistances(label, 'yard', 'vi')).toBe('Đi xa từ 150 yard (total), carry khoảng 130 yard')
    expect(showDistances(label, 'metre', 'vi')).toBe('Đi xa từ 135 m (total), carry khoảng 120 m')
    expect(withCarry(c('tee', 'Carry 180 y or more'), 'en').parts[0].label_vi).toBe('Total 180 y or more, carry about 160 y')
    expect(withCarry(c('approach', 'Từ 95 y trở lên'), 'vi').parts[0].label_vi).toBe('Từ 95 y trở lên')
  })
})
