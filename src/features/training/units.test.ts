import { describe, expect, it } from 'vitest'
import { showDistances as d } from './units'

describe('đơn vị khoảng cách', () => {
  it('mặc định yard: viết rõ yard, giữ feet', () => {
    expect(d('Đi xa từ 150 y', 'yard', 'vi')).toBe('Đi xa từ 150 yard')
    expect(d('Từ 20–25 y, dừng trong 6 ft', 'yard', 'vi')).toBe('Từ 20–25 yard, dừng trong 6 ft')
    expect(d('From 95 y or more', 'yard', 'en')).toBe('From 95 yards or more')
    expect(d('a 30-yard-wide zone', 'yard', 'en')).toBe('a 30-yard-wide zone')
  })
  it('đổi sang mét, cả dãy số', () => {
    expect(d('Đi xa từ 150 y', 'metre', 'vi')).toBe('Đi xa từ 135 m')
    expect(d('Từ 20–25 y, dừng trong 5 ft', 'metre', 'vi')).toBe('Từ 18–23 m, dừng trong 1,5 m')
    expect(d('Bài range 75–95–110 y', 'metre', 'vi')).toBe('Bài range 70–85–100 m')
    expect(d('đổi mục tiêu sau mỗi bóng 100, 125, 150 y.', 'metre', 'vi')).toBe('đổi mục tiêu sau mỗi bóng 90, 115, 135 m.')
    expect(d('a 30-yard-wide zone, 3 feet', 'metre', 'en')).toBe('a 27-m-wide zone, 0.9 m')
  })
  it('bài viết bằng mét: mặc định thành yard, đổi mét thì tính từ yard', () => {
    expect(d('Chọn ba mục tiêu 30, 40 và 50 m.', 'yard', 'vi', true)).toBe('Chọn ba mục tiêu 30, 40 và 50 yard.')
    expect(d('Đồng hồ 1 mét', 'yard', 'vi', true)).toBe('Đồng hồ 1 yard')
    expect(d('Chạy 20 m', 'yard', 'vi')).toBe('Chạy 20 m')
  })
  it('không đụng số bóng, tỉ lệ, chữ thường, cm', () => {
    for (const s of ['Mỗi mục tiêu đánh 3 bóng', 'Chọn 5 mục tiêu', '10 minutes', 'đạt 22/50', 'trong 50 cm quanh lỗ', '3 yếu tố'])
      for (const u of ['yard', 'metre'] as const) expect(d(s, u, 'vi', true)).toBe(s)
    expect(d('đạt 22/50, 10 ft: 4 kiểu', 'metre', 'vi')).toBe('đạt 22/50, 3 m: 4 kiểu')
  })
  it('bỏ chú thích mét thừa', () => {
    expect(d('cách 5 ft (1,5 m).', 'yard', 'vi', true)).toBe('cách 5 ft.')
    expect(d('Putt 5 bóng từ 6 ft (khoảng 1,8 m).', 'metre', 'vi')).toBe('Putt 5 bóng từ 1,8 m.')
  })
})
