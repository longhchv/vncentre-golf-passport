import { describe, expect, it } from 'vitest'
import { divisionFor, fitsDivision, splitByFit, type UpcomingEvent } from './events'

describe('divisionFor', () => {
  it('khớp bảng VGA Junior Tour đã đánh', () => {
    expect(divisionFor(2016, 2025)).toBe(9)
    expect(divisionFor(2016, 2026)).toBe(11)
    expect(divisionFor(2016, 2027)).toBe(11)
    expect(divisionFor(2016, 2028)).toBe(13)
    expect(divisionFor(1989, 2027)).toBeNull()
    expect(divisionFor(null, 2027)).toBeNull()
  })
})
describe('fitsDivision', () => {
  it.each([
    ['Bảng tuổi U11 – U21', 11, 'yes'], ['Bảng tuổi U11 – U21', 9, 'no'],
    ['Bảng U9 (poster ghi U9 & U10), U11, U13, U15, U18', 13, 'yes'],
    ['40 VĐV: top 8 mỗi bảng U9, U11, U13, U15, U18', 21, 'no'],
    ['11–18 tuổi', 11, 'yes'], ['13–18 tuổi', 11, 'no'], ['5–12 tuổi', 11, 'yes'], ['5–12 tuổi', 15, 'no'],
    ['Nam/nữ 13–18 tuổi (HDC nam ≤10.0, nữ ≤12.0); bảng Development C 10–12 tuổi', 11, 'yes'],
    ['8 tuổi trở xuống đến 15–18 (5 nhóm)', 11, 'yes'], ['Dưới 18 tuổi, thi đấu đồng đội quốc gia', 21, 'no'],
    ['Đang cập nhật', 11, 'unknown'], ['Junior quốc tế', 11, 'unknown'], [null, 11, 'unknown'],
  ] as const)('%s · U%s → %s', (text, div, out) => expect(fitsDivision(text, div)).toBe(out))
})
it('tách giải hợp tuổi, chưa rõ tuổi; bỏ giải nghiệp dư người lớn', () => {
  const e = (name: string, age_text: string) => ({ name, age_text }) as UpcomingEvent
  const r = splitByFit([e('a', 'Bảng tuổi U11 – U21'), e('b', 'Đang cập nhật'), e('c', 'Nữ nghiệp dư'), e('d', '13–18 tuổi')], 11)
  expect(r.fit.map((x) => x.name)).toEqual(['a'])
  expect(r.unknown.map((x) => x.name)).toEqual(['b'])
})
