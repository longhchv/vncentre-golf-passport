import { describe, expect, it } from 'vitest'
import { pluralUnit, shortDate } from './format'

describe('định dạng cho HLV nước ngoài (29/11/2026)', () => {
  it('ngày ngắn: tiếng Anh "3 Dec", tiếng Việt "3/12"', () => {
    expect(shortDate('2026-12-03', 'en')).toBe('3 Dec')
    expect(shortDate('2026-01-15', 'en')).toBe('15 Jan')
    expect(shortDate('2026-12-03', 'vi')).toBe('3/12')
  })

  it('số nhiều đơn vị tiếng Anh', () => {
    expect(pluralUnit('session', 4, 'en')).toBe('sessions')
    expect(pluralUnit('session', 1, 'en')).toBe('session')
    expect(pluralUnit('visit', 2, 'en')).toBe('visits')
    expect(pluralUnit('event', 3, 'en')).toBe('events')
    expect(pluralUnit('class', 2, 'en')).toBe('classes')
    expect(pluralUnit('practice round', 2, 'en')).toBe('practice rounds')
    expect(pluralUnit('balls', 2, 'en')).toBe('balls')
    expect(pluralUnit('buổi', 4, 'vi')).toBe('buổi')
  })
})
