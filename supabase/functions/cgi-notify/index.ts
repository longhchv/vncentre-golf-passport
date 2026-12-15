// Edge Function: gửi email thông báo khoá CGI tới các thầy cô đã đăng ký (spec 40).
//   { notice_id: uuid, dry_run: boolean }
// Chỉ quản trị VN Centre / National Tutor (cgi_is_staff). dry_run → trả số người nhận, không gửi.
// Gửi thật: email từng người (Brevo), tối đa 200 người mỗi lần, ghi emailed_at / emailed_count vào cgi_notices.

import { createClient } from 'npm:@supabase/supabase-js@2'
import { corsHeaders, json } from '../_shared/cors.ts'
import { sendEmailHtml } from '../_shared/messaging.ts'

const MAX = 200
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!)

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  const url = Deno.env.get('SUPABASE_URL')!
  const caller = createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
  })
  const { data: u } = await caller.auth.getUser()
  if (!u.user) return json({ error: 'unauthorized' }, 401)
  const { data: staff } = await caller.rpc('cgi_is_staff')
  if (staff !== true) return json({ error: 'forbidden' }, 403)

  const body = await req.json().catch(() => ({}))
  const db = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } })
  const { data: n } = await db.from('cgi_notices').select('id, course, title, body').eq('id', body.notice_id).maybeSingle()
  if (!n) return json({ error: 'notice_not_found' }, 404)
  const { data: course } = await db.from('cgi_prep_courses').select('label').eq('course', n.course).maybeSingle()
  const { data: regs } = await db.from('cgi_teacher_regs').select('email, full_name').eq('course', n.course).neq('status', 'cancelled')
  const seen = new Set<string>()
  const to = (regs ?? []).filter((r) => {
    const e = String(r.email ?? '').trim().toLowerCase()
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(e) || seen.has(e)) return false
    seen.add(e)
    return true
  }).slice(0, MAX)
  if (body.dry_run !== false) return json({ dry_run: true, recipients: to.length, total: (regs ?? []).length })

  const label = course?.label || n.course.toUpperCase()
  const link = 'https://cgi.vncentre.net/giao-vien/'
  const subject = `[${label}] ${n.title}`
  let sent = 0
  const errors: string[] = []
  for (const r of to) {
    const html = `<div style="font-family:Arial,sans-serif;color:#0B2349;max-width:560px;margin:0 auto;padding:24px">
  <p style="margin:0 0 4px;color:#F26639;font-weight:bold">CGI Việt Nam · ${esc(label)}</p>
  <h2 style="margin:0 0 16px">${esc(n.title)}</h2>
  <p>Kính gửi thầy cô ${esc(String(r.full_name ?? ''))},</p>
  <div style="white-space:pre-line;line-height:1.6">${esc(n.body)}</div>
  <p style="margin:24px 0"><a href="${link}" style="display:inline-block;background:#F26639;color:#fff;text-decoration:none;padding:12px 22px;border-radius:10px;font-weight:bold">Mở tài khoản khoá học</a></p>
  <p style="color:#777;font-size:12px">Ban tổ chức khoá HLV Golf Cộng đồng CGI · Dự án Phát triển Golf trẻ R&A – VGA</p>
</div>`
    const res = await sendEmailHtml(String(r.email).trim(), subject, html, 'cgi-notice')
    if (res.ok) sent++
    else errors.push(res.error ?? 'error')
  }
  await db.from('cgi_notices').update({ emailed_at: new Date().toISOString(), emailed_count: sent }).eq('id', n.id)
  return json({ sent, failed: errors.length, errors: [...new Set(errors)].slice(0, 5) })
})
