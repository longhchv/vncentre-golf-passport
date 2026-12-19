// Edge Function: cổng nối web "Lãnh sự – Hành trình ký ức" (cls.vncentre.net, Cloudflare Worker cls-api) ↔ Golf Passport.
// Spec 33. Máy chủ gọi máy chủ, không dùng từ trình duyệt.
//
//   POST JSON, header X-CLS-Key: <CLS_API_KEY> (Supabase secret, Worker cls-api giữ cùng giá trị)
//   { action: 'issue', cls_person_id, full_name, contact, birth_year?, decision?,
//     notify?: { email?, profile_url?, display_name? } }
//     → { result: 'ok', action, student_code, emailed? } | { result: 'suspect', reason, candidates } | { result: 'error', error }
//   { action: 'timeline', people: [{ code, full_name }, …] }   (spec 34, tối đa 100 người)
//     → { result: 'ok', people: [{ code, status, items: [{ ref, kind, title, year, date, place, detail }] }] }
//
// Sai / thiếu khoá → 401. Logic nằm trong hàm SQL cls_issue_person (chỉ service_role gọi được).
// Email (Brevo) chỉ gửi khi cấp mới / nhận lại thành công và có notify.email.

import { createClient } from 'npm:@supabase/supabase-js@2'
import { brandedEmail, sendEmailHtml } from '../_shared/messaging.ts'

const MAX_BODY = 64 * 1024
const APP_URL = 'https://app.vncentre.net'

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } })
}

async function sameKey(given: string, expected: string) {
  const enc = new TextEncoder()
  const [a, b] = await Promise.all([given, expected].map((s) => crypto.subtle.digest('SHA-256', enc.encode(s))))
  const x = new Uint8Array(a)
  const y = new Uint8Array(b)
  let diff = 0
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i]
  return diff === 0
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!)

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  const expected = Deno.env.get('CLS_API_KEY') ?? ''
  if (expected.length < 32) {
    console.error('CLS_API_KEY chưa đặt hoặc quá ngắn')
    return json({ error: 'not_configured' }, 503)
  }
  if (!(await sameKey(req.headers.get('x-cls-key') ?? '', expected))) return json({ error: 'unauthorized' }, 401)

  const raw = await req.text()
  if (raw.length > MAX_BODY) return json({ error: 'body_too_large' }, 413)
  let body: Record<string, unknown>
  try {
    body = JSON.parse(raw)
  } catch {
    return json({ error: 'invalid_json' }, 400)
  }
  if (!body || typeof body !== 'object' || Array.isArray(body)) return json({ error: 'invalid_json' }, 400)
  if (body.action !== 'issue' && body.action !== 'timeline') return json({ error: 'unknown_action' }, 400)

  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } })

  // Mốc golf cho "Dòng thời gian cuộc đời" bên web Lãnh sự (chỉ đọc; điều kiện nằm trong hàm SQL cls_timeline)
  if (body.action === 'timeline') {
    const people = Array.isArray(body.people) ? body.people.slice(0, 100).map((x) => ({
      code: String((x as Record<string, unknown>)?.code ?? '').slice(0, 32),
      full_name: String((x as Record<string, unknown>)?.full_name ?? '').slice(0, 120),
    })) : null
    if (!people) return json({ result: 'error', error: 'people_required' }, 400)
    const { data, error } = await db.rpc('cls_timeline', { p: { people } })
    if (error) return json({ result: 'error', error: error.message.split(':')[0].trim() }, 400)
    return json(data)
  }
  const { data, error } = await db.rpc('cls_issue_person', {
    p: {
      cls_person_id: String(body.cls_person_id ?? ''),
      full_name: String(body.full_name ?? ''),
      contact: String(body.contact ?? ''),
      birth_year: body.birth_year ?? null,
      decision: String(body.decision ?? 'auto'),
    },
  })
  if (error) return json({ result: 'error', error: error.message.split(':')[0].trim() }, 400)
  const res = data as { result: string; action?: string; student_code?: string }

  // Gửi email: mã VNC + đường dẫn hồ sơ + cách đăng nhập (chỉ khi vừa cấp / nhận lại, không gửi lại khi 'already')
  const notify = (body.notify ?? {}) as { email?: string; profile_url?: string; display_name?: string }
  let emailed: boolean | undefined
  if (res.result === 'ok' && res.action !== 'already' && typeof notify.email === 'string' && /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(notify.email)) {
    const name = esc(String(notify.display_name || body.full_name || ''))
    const profile = typeof notify.profile_url === 'string' && notify.profile_url.startsWith('https://cls.vncentre.net/') ? notify.profile_url : ''
    const html = brandedEmail({
      viTitle: `Mã VNC của ${name}: ${esc(res.student_code ?? '')}`,
      viBody: `Hồ sơ của ${name} đã được đăng trên trang "Lãnh sự – Hành trình ký ức"` +
        (profile ? ` tại <a href="${profile}">${profile}</a>` : '') +
        `. Mã VNC là mã định danh trọn đời, dùng chung cho các dịch vụ của VN Centre.<br><br>` +
        `Để đăng nhập, vào ${APP_URL} và đăng nhập bằng chính email này (nhận mã 6 số), không cần nhớ mã VNC; hồ sơ và mã VNC sẽ tự nhận về tài khoản.`,
      enBody: `Your VNC ID is ${esc(res.student_code ?? '')}. Sign in at ${APP_URL} with this email (6-digit code) to claim it; no need to remember the code.`,
      button: profile ? 'Xem hồ sơ' : 'Đăng nhập Golf Passport',
      link: profile || APP_URL,
    })
    const sent = await sendEmailHtml(notify.email, `Mã VNC của ${String(notify.display_name || body.full_name || '')}`, html, 'cls-issue')
    emailed = sent.ok
    if (!sent.ok) console.error('cls-bridge email', sent.error)
  }
  return json(emailed === undefined ? res : { ...res, emailed })
})
