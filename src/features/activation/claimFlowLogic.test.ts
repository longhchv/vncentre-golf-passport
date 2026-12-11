import { describe, expect, it } from 'vitest'
import { dobToIso, isInAppBrowser, yearOptions } from './claimFlowLogic'

describe('dobToIso', () => {
  it('ghép ngày hợp lệ', () => {
    expect(dobToIso('14', '3', '2019')).toBe('2019-03-14')
    expect(dobToIso('29', '2', '2020')).toBe('2020-02-29')
  })
  it('từ chối ngày không có thật hoặc thiếu ô', () => {
    expect(dobToIso('31', '2', '2019')).toBeNull()
    expect(dobToIso('29', '2', '2019')).toBeNull()
    expect(dobToIso('', '3', '2019')).toBeNull()
    expect(dobToIso('14', '13', '2019')).toBeNull()
  })
})

describe('yearOptions', () => {
  it('2–20 tuổi, mới nhất trước', () => {
    const y = yearOptions(new Date(2026, 11, 11))
    expect(y[0]).toBe(2024)
    expect(y[y.length - 1]).toBe(2006)
  })
})

describe('isInAppBrowser', () => {
  it('nhận ra Zalo và Facebook', () => {
    expect(isInAppBrowser('Mozilla/5.0 (iPhone) Zalo iOS/23.10')).toBe(true)
    expect(isInAppBrowser('Mozilla/5.0 (iPhone) [FBAN/FBIOS;FBAV/450.0]')).toBe(true)
    expect(isInAppBrowser('Mozilla/5.0 (iPhone) Version/17.0 Mobile/15E148 Safari/604.1')).toBe(false)
  })
})
