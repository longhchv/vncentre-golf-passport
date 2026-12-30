import { describe, expect, it } from 'vitest'
import { formatGameCode, gameCode } from './gameCode'

describe('mã nối game', () => {
  it('nhận mã có gạch, chữ thường, khoảng trắng', () => {
    expect(gameCode(' abcd-2345 ')).toBe('ABCD2345')
    expect(gameCode('ABCD2345XYZ')).toBe('ABCD2345')
  })
  it('tự thêm gạch khi gõ', () => {
    expect(formatGameCode('abc')).toBe('ABC')
    expect(formatGameCode('abcd2')).toBe('ABCD-2')
  })
})
