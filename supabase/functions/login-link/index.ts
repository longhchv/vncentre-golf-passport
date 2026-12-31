// Edge Function: đăng nhập không cần mã VNC (spec 34). Gọi từ trình duyệt, không cần JWT.
//
//   POST { action: 'redeem', token }      → trang /vao/<mã>: CHỈ gọi khi người dùng bấm "Vào hồ sơ của con"
//        → { token_hash, type: 'magiclink', needs_email } — trình duyệt gọi supabase.auth.verifyOtp({ token_hash, type })
//        | { error: 'invalid' | 'used' | 'expired' | ... }
//   POST { action: 'sso_session', code, app? } → trang web khác tên miền đổi mã một lần từ /sso?app=<app> lấy phiên riêng
//        app: 'hdcp' (mặc định, app Handicap hdcp.vncentre.net) | 'coach' (coach.vncentre.net, spec 35) | 'golftre' | 'cgi' (cgi.vncentre.net, spec 37)
//        → { token_hash, type: 'magiclink' } | { error: 'invalid_code' | 'code_used' | 'code_expired' | 'invalid_app' }
//
// Mã /vao và mã đổi chỉ lưu dạng băm trong DB; hàm SQL login_link_* và sso_consume_user chỉ service_role gọi được.
// Tài khoản chưa có email (tạo từ đường dẫn /vao, hoặc chỉ có SĐT) được gán email nội bộ ẩn g-<id>@noemail.vncentre.net
// để Supabase tạo được phiên; app mời người dùng thêm email thật (xác nhận bằng mã 6 số, auth-otp purpose verify_email).

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2'
import { corsHeaders, json } from '../_shared/cors.ts'

const HIDDEN_DOMAIN = '@noemail.vncentre.net'
const TOKEN_RE = /^[A-Za-z0-9_-]{20,80}$/
const isHidden = (email?: string | null) => Boolean(email && email.toLowerCase().endsWith(HIDDEN_DOMAIN))

/**
 * Email để tạo phiên: email thật ĐÃ XÁC THỰC nếu có. Không có (hoặc email chưa xác thực) thì gán email ẩn:
 * mở phiên bằng magic link sẽ đánh dấu email đã xác thực, nên không được dùng email chưa ai xác minh
 * (nếu không, mục 2.1 có thể nhận con theo email gõ nhầm / của người khác). Người dùng được mời xác nhận email lại.
 */
async function sessionEmail(db: SupabaseClient, userId: string, seed: string): Promise<string> {
  const { data, error } = await db.auth.admin.getUserById(userId)
  if (error || !data.user) throw new Error('user_not_found')
  if (data.user.email && (data.user.email_confirmed_at || isHidden(data.user.email))) return data.user.email
  const email = `g-${seed}${HIDDEN_DOMAIN}`
  const { error: upErr } = await db.auth.admin.updateUserById(userId, { email, email_confirm: true })
  if (upErr) throw new Error(`update_failed: ${upErr.message}`)
  return email
}

async function magicLink(db: SupabaseClient, email: string) {
  const { data, error } = await db.auth.admin.generateLink({ type: 'magiclink', email })
  if (error || !data.properties?.hashed_token) throw new Error(`link_failed: ${error?.message ?? ''}`)
  return data.properties.hashed_token
}

async function redeem(db: SupabaseClient, token: string) {
  if (!TOKEN_RE.test(token)) return json({ error: 'invalid' }, 400)
  const { data: info, error } = await db.rpc('login_link_check', { p_token: token })
  if (error) throw error
  if (info.error) return json({ error: info.error }, info.error === 'invalid' ? 404 : 410)

  let userId: string | null = info.user_id
  if (!userId) {
    // Phụ huynh chưa có tài khoản: tạo tài khoản với email ẩn (không tin email ghi trong đơn khi chưa xác nhận)
    const email = `g-${info.guardian_id}${HIDDEN_DOMAIN}`
    const { data: existing } = await db.rpc('auth_user_id_by_email', { p_email: email })
    if (existing) {
      userId = existing as string
    } else {
      const { data: created, error: cErr } = await db.auth.admin.createUser({
        email, email_confirm: true, user_metadata: { full_name: info.full_name ?? undefined, created_via: 'login_link' },
      })
      if (cErr || !created.user) throw new Error(`create_failed: ${cErr?.message ?? ''}`)
      userId = created.user.id
    }
  }
  const email = await sessionEmail(db, userId!, userId!)
  // Đánh dấu đã dùng NGAY trước khi trả phiên: bấm hai nơi cùng lúc thì nơi sau nhận 'used'
  const { data: fin, error: fErr } = await db.rpc('login_link_finish', { p_link: info.link_id, p_guardian: info.guardian_id, p_user: userId })
  if (fErr) throw fErr
  if (fin.error) return json({ error: fin.error }, 410)
  return json({ token_hash: await magicLink(db, email), type: 'magiclink', needs_email: isHidden(email) })
}

// Các app được đổi mã lấy phiên từ trình duyệt. 'league' không có ở đây: app giải đổi mã qua league-bridge (máy chủ).
const SESSION_APPS = new Set(['hdcp', 'coach', 'golftre', 'cgi', 'vuphuong'])

async function ssoSession(db: SupabaseClient, code: string, app: string) {
  if (!SESSION_APPS.has(app)) return json({ error: 'invalid_app' }, 400)
  if (!TOKEN_RE.test(code)) return json({ error: 'invalid_code' }, 400)
  const { data, error } = await db.rpc('sso_consume_user', { p_code: code, p_app: app })
  if (error) throw error
  if (data.error) return json({ error: data.error }, 400)
  const email = await sessionEmail(db, data.user_id, data.user_id)
  return json({ token_hash: await magicLink(db, email), type: 'magiclink' })
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  let body: Record<string, unknown>
  try {
    body = await req.json()
  } catch {
    return json({ error: 'invalid_json' }, 400)
  }
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } })
  try {
    if (body.action === 'redeem') return await redeem(db, String(body.token ?? ''))
    if (body.action === 'sso_session') return await ssoSession(db, String(body.code ?? ''), String(body.app ?? 'hdcp'))
    return json({ error: 'unknown_action' }, 400)
  } catch (e) {
    console.error(e)
    return json({ error: 'server_error' }, 500)
  }
})
