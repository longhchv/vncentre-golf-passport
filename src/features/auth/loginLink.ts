import { supabase } from '@/lib/supabase'

// Spec 34: đăng nhập không cần nhớ mã VNC — đường dẫn /vao (Edge Function login-link), "Đăng nhập bằng VN Centre" (/sso)

/** Tài khoản tạo từ đường dẫn /vao chưa có email thật mang email nội bộ ẩn: app coi như chưa có email */
export const HIDDEN_EMAIL_DOMAIN = '@noemail.vncentre.net'
export function isHiddenEmail(email: string | null | undefined): boolean {
  return Boolean(email && email.toLowerCase().endsWith(HIDDEN_EMAIL_DOMAIN))
}
/** Email hiển thị cho người dùng: bỏ email ẩn */
export function visibleEmail(email: string | null | undefined): string | null {
  return email && !isHiddenEmail(email) ? email : null
}

export class LoginLinkError extends Error {
  constructor(public code: string) {
    super(code)
  }
}

export interface RedeemResult {
  token_hash: string
  type: 'magiclink'
  needs_email: boolean
}

/** Chỉ gọi khi người dùng bấm nút (không gọi lúc tải trang: Zalo/Messenger mở trước đường dẫn để làm ô xem trước) */
export async function redeemLoginLink(token: string): Promise<RedeemResult> {
  const { data, error } = await supabase!.functions.invoke('login-link', { body: { action: 'redeem', token } })
  if (error) {
    const ctx = (error as { context?: Response }).context
    const detail = ctx ? await ctx.json().catch(() => null) : null
    throw new LoginLinkError(detail?.error ?? 'network')
  }
  return data as RedeemResult
}

/** Đường dẫn quay lại sau đăng nhập: chỉ nhận đường dẫn trong app (bắt đầu bằng một dấu /) */
export function safeNext(next: string | null | undefined): string | null {
  return next && next.startsWith('/') && !next.startsWith('//') ? next : null
}

const SKIP_KEY = 'vnc-claims-later'
/** Phụ huynh bấm "Để sau" ở màn nhận con: không hỏi lại trong phiên trình duyệt này */
export function claimsSkipped(): boolean {
  try {
    return sessionStorage.getItem(SKIP_KEY) === '1'
  } catch {
    return false
  }
}
export function skipClaims() {
  try {
    sessionStorage.setItem(SKIP_KEY, '1')
  } catch {
    // trình duyệt chặn bộ nhớ: chỉ là sẽ hỏi lại
  }
}
