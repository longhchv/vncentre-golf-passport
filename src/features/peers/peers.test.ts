import { describe, expect, it } from 'vitest'
import { ageFrom, averageDriver, clubRow, CLUBS, heightScale, longestDrive, weightScale } from './peers'
import { STARS, starsFor } from './stars'

describe('so với bạn cùng tuổi', () => {
  it('tuổi theo năm và tháng; chỉ có năm sinh thì ước lượng', () => {
    expect(ageFrom('2016-08-04', null, '2026-12-24')).toMatchObject({ years: 10, months: 4, exact: true })
    expect(ageFrom('2016-08-25', null, '2026-12-24')).toMatchObject({ years: 10, months: 3 })
    expect(ageFrom(null, 2016, '2026-12-24')).toMatchObject({ years: 10, exact: false })
    expect(ageFrom(null, null, '2026-12-24')).toBeNull()
  })
  it('chiều cao khớp bảng WHO 2007 (nam, nữ 10 tuổi; nam 19 tuổi)', () => {
    expect(heightScale('male', 10, 137.8)).toMatchObject({ marks: [125, 131, 138, 144, 151], band: 'mid', percent: 50 })
    expect(heightScale('female', 10, 124)!.band).toBe('muchLow')
    expect(heightScale('male', 19, 185)!.band).toBe('high')
    expect(heightScale('male', 4, 100)).toBeNull()
  })
  it('cân nặng theo ngưỡng BMI của WHO, cần chiều cao', () => {
    const w = weightScale('male', 10, 140, 32)!
    expect(w).toMatchObject({ low: 27, mid: 32, high: 36, veryHigh: 42, band: 'ok' })
    expect(weightScale('male', 10, 140, 26)!.band).toBe('under')
    expect(weightScale('male', 10, 140, 39)!.band).toBe('over')
    // WHO: cân nặng trung vị nam 10 tuổi 31,2 kg
    expect(weightScale('male', 10, null, 32)).toMatchObject({ guess: true, average: 31, band: null })
  })
  it('driver: khớp mốc đã đo, tăng theo tuổi', () => {
    expect(Math.round(averageDriver('female', 10.5)!)).toBe(164)
    expect(Math.round(averageDriver('male', 10.5)!)).toBe(175)
    for (const s of ['male', 'female'] as const)
      for (let a = 6.5; a < 18; a += 0.5) expect(averageDriver(s, a + 0.5)!).toBeGreaterThanOrEqual(averageDriver(s, a)!)
    expect(averageDriver('male', 5)).toBeNull()
  })
  it('xếp mức: 150 trung bình, 190 xa, 220 rất xa, 130 ngắn (nam 10 tuổi 4 tháng)', () => {
    const at = (y: number) => clubRow('male', 10 + 4 / 12, 'dr', y)!.reach
    expect([at(130), at(150), at(190), at(220)]).toEqual(['short', 'average', 'long', 'veryLong'])
  })
  it('gậy ngắn dần từ driver đến LW', () => {
    const avg = CLUBS.map(([c]) => clubRow('male', 12, c, null)!.avg)
    avg.forEach((v, i) => { if (i) expect(v).toBeLessThanOrEqual(avg[i - 1]) })
  })
  it('kỷ lục và mốc golfer nổi tiếng', () => {
    expect(longestDrive('male', 10)).toEqual({ from: 10, to: 11, yards: 250, year: 2021 })
    expect(longestDrive('male', 16)).toBeNull()
    expect(starsFor(10).same.map((x) => x.name)).toContain('Tiger Woods')
    expect(starsFor(10).same.length + starsFor(10).others.reduce((n, g) => n + g.list.length, 0)).toBe(STARS.length)
    expect(starsFor(10).others[0].age).toBe(2)
    for (let a = 2; a <= 17; a++) expect(starsFor(a).same.length).toBeGreaterThan(0)
    expect(starsFor(18).same).toEqual([])
    expect(starsFor(5).same[0].name).toBe('Vũ Khôi')
    for (const x of STARS) for (const [u, vi, en] of x.videos ?? []) {
      expect(u).toMatch(/^https:\/\/www\.youtube\.com\/(watch\?v=|shorts\/)[\w-]{11}$/)
      expect(vi && en).toBeTruthy()
    }
    expect(new Set(STARS.map((x) => x.name + x.age)).size).toBe(STARS.length)
    expect(STARS.map((x) => x.age)).toEqual(STARS.map((x) => x.age).sort((a, b) => a - b))
    for (const x of STARS) expect(x.url).toMatch(/^https?:/)
  })
})
