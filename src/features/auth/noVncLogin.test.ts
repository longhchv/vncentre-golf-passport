import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { describe, expect, it } from 'vitest'
import vi from '@/i18n/vi.json'
import en from '@/i18n/en.json'
import { parseIdentifier } from './phone'
import { isHiddenEmail, safeNext, visibleEmail } from './loginLink'

// Spec 34 mục 4 · tiêu chí 7 (không màn đăng nhập nào bắt nhập mã VNC) và phần giao diện của tiêu chí 3
// (trang /vao không dùng mã khi tải trang). Phần máy chủ: supabase/tests/076_login_without_vnc.sql.

const read = (p: string) => readFileSync(resolve(__dirname, '../../..', p), 'utf8')

// Mọi màn người dùng đi qua để đăng nhập / đăng ký / vào hồ sơ
const LOGIN_SCREENS = [
  'src/pages/auth/LoginPage.tsx',
  'src/pages/auth/SignupPage.tsx',
  'src/pages/auth/ForgotPasswordPage.tsx',
  'src/pages/auth/ResetPasswordPage.tsx',
  'src/pages/auth/VaoPage.tsx',
  'src/pages/auth/SsoPage.tsx',
  'src/features/auth/QuickSignIn.tsx',
  'src/features/auth/OtpStep.tsx',
  'src/features/auth/PhoneField.tsx',
  'src/features/findchild/ClaimChildrenPage.tsx',
  'src/features/findchild/FindByPhonePage.tsx',
]

function lookup(dict: unknown, key: string): string {
  const v = key.split('.').reduce<unknown>((o, k) => (o as Record<string, unknown> | undefined)?.[k], dict)
  return typeof v === 'string' ? v : ''
}

describe('tiêu chí 7: không màn đăng nhập nào yêu cầu nhập mã VNC', () => {
  it('ô đăng nhập không nhận mã VNC (chỉ email hoặc SĐT)', () => {
    expect(parseIdentifier('VNC-123456')).toBeNull()
    expect(parseIdentifier('vnc123456')).toBeNull()
    expect(parseIdentifier('me@example.com')).toEqual({ email: 'me@example.com' })
  })

  it.each(LOGIN_SCREENS)('%s: không có ô nhập nào nói tới mã VNC / mã sổ', (file) => {
    const src = read(file)
    // Nhãn, gợi ý, chữ mờ của ô nhập
    const keys = [...src.matchAll(/(?:label|hint|placeholder)=\{t\('([\w.]+)'/g)].map((m) => m[1])
    for (const k of keys) {
      for (const dict of [vi, en]) {
        const text = lookup(dict, k)
        expect(text, `${file} · ${k}`).not.toMatch(/VNC|mã sổ|passport code/i)
      }
    }
    expect(src).not.toMatch(/student_code|passport_code/)
  })
})

describe('tiêu chí 3 (giao diện): /vao không dùng mã khi tải trang', () => {
  // Bỏ chú thích: chỉ xét code
  const src = read('src/pages/auth/VaoPage.tsx').replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '')
  it('không chạy gì lúc tải trang (không effect, không query)', () => {
    expect(src).not.toMatch(/useEffect|useLayoutEffect|useQuery|useMutation|loader/)
  })
  it('chỉ gọi máy chủ trong hàm của nút "Vào hồ sơ của con"', () => {
    const calls = [...src.matchAll(/redeemLoginLink\(/g)]
    expect(calls).toHaveLength(1)
    const enter = src.slice(src.indexOf('async function enter()'), src.indexOf('if (step ==='))
    expect(enter).toContain('redeemLoginLink(token)')
    expect(src).toMatch(/onClick=\{\(\) => void enter\(\)\}/)
  })
})

describe('email ẩn và đường dẫn quay về', () => {
  it('email nội bộ ẩn không hiện ra', () => {
    expect(isHiddenEmail('g-1@noemail.vncentre.net')).toBe(true)
    expect(visibleEmail('G-1@NOEMAIL.vncentre.net')).toBeNull()
    expect(visibleEmail('me@example.com')).toBe('me@example.com')
  })
  it('chỉ nhận đường dẫn trong app', () => {
    expect(safeNext('/sso?app=league')).toBe('/sso?app=league')
    expect(safeNext('//evil.com')).toBeNull()
    expect(safeNext('https://evil.com')).toBeNull()
    expect(safeNext(null)).toBeNull()
  })
})
