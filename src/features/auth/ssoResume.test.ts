import { beforeEach, describe, expect, it } from 'vitest'
import { clearSso, pendingSso, rememberSso } from './loginLink'

// Môi trường kiểm thử là Node: giả lập localStorage
const store = new Map<string, string>()
globalThis.localStorage = {
  getItem: (k: string) => store.get(k) ?? null,
  setItem: (k: string, v: string) => void store.set(k, v),
  removeItem: (k: string) => void store.delete(k),
  clear: () => store.clear(),
  key: () => null,
  get length() {
    return store.size
  },
} as Storage

// Đăng nhập bằng VN Centre từ trang ngoài: nhớ yêu cầu /sso để quay lại sau khi đăng nhập
describe('ghi nhớ yêu cầu SSO đang dở', () => {
  beforeEach(() => localStorage.clear())

  it('nhớ và trả lại đường dẫn /sso còn hạn', () => {
    rememberSso('/sso?app=coach&return=https%3A%2F%2Fcoach.vncentre.net%2F', 1000)
    expect(pendingSso(1000 + 60_000)).toBe('/sso?app=coach&return=https%3A%2F%2Fcoach.vncentre.net%2F')
  })

  it('hết hạn sau 30 phút', () => {
    rememberSso('/sso?app=coach&return=x', 0)
    expect(pendingSso(31 * 60 * 1000)).toBeNull()
    expect(localStorage.getItem('vnc-sso-pending')).toBeNull()
  })

  it('chỉ nhận đường dẫn /sso trong app', () => {
    rememberSso('https://evil.example/sso?x', 0)
    rememberSso('/account', 0)
    expect(pendingSso(1)).toBeNull()
    localStorage.setItem('vnc-sso-pending', JSON.stringify({ path: '//evil.example', at: 0 }))
    expect(pendingSso(1)).toBeNull()
  })

  it('xoá sau khi dùng', () => {
    rememberSso('/sso?app=coach&return=x', 0)
    clearSso()
    expect(pendingSso(1)).toBeNull()
  })
})
