// Edge Function: cổng cho app VN Centre Golf Simulator và Hiệp sĩ Golf (spec 40). App game gọi thẳng, không cần JWT.
//   POST { action: 'start', label }        → { code, poll, expires_in }   (code hiện trên máy chơi, poll giữ kín trong máy)
//   POST { action: 'poll', poll }          → { status: 'wait' | 'expired' } | { status: 'ok', token, code: 'VNC-…', name }
//   POST { action: 'sync', token, ... }    → xem hàm SQL game_sync
//   POST { action: 'unlink', token }       → { ok }
// Khoá máy (token) chỉ đọc/ghi được dữ liệu game của đúng một học viên; máy chủ chỉ lưu mã băm.

import { createClient } from 'npm:@supabase/supabase-js@2'
import { corsHeaders, json } from '../_shared/cors.ts'
import { planFor } from '../_shared/sg-plan.js'

const MAX_BODY = 1_500_000
const ALPHA = '23456789ABCDEFGHJKMNPQRSTUVWXYZ' // bỏ 0, 1, I, L, O cho khỏi nhầm
const SECRET_RE = /^[A-Za-z0-9_-]{43}$/

const secret = () => btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
const sha256 = async (s: string) => [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)))].map((b) => b.toString(16).padStart(2, '0')).join('')
function linkCode() {
  let out = ''
  while (out.length < 8) for (const b of crypto.getRandomValues(new Uint8Array(16))) if (b < 248 && out.length < 8) out += ALPHA[b % 31]
  return out
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  const raw = await req.text()
  if (raw.length > MAX_BODY) return json({ error: 'too_large' }, 413)
  let body: Record<string, unknown>
  try {
    body = JSON.parse(raw)
  } catch {
    return json({ error: 'invalid_json' }, 400)
  }
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } })
  try {
    if (body?.action === 'start') {
      for (let i = 0; i < 4; i++) {
        const code = linkCode(), poll = secret()
        const { data, error } = await db.rpc('game_link_start', { p_code: code, p_poll_hash: await sha256(poll), p_label: String(body.label ?? '') })
        if (error) throw error
        if (data.ok) return json({ code, poll, expires_in: data.expires_in })
        if (data.error !== 'retry') return json({ error: data.error }, 429)
      }
      return json({ error: 'busy' }, 429)
    }
    if (body?.action === 'poll') {
      const poll = String(body.poll ?? '')
      if (!SECRET_RE.test(poll)) return json({ error: 'invalid' }, 400)
      const token = secret()
      const { data, error } = await db.rpc('game_link_poll', { p_poll_hash: await sha256(poll), p_token_hash: await sha256(token) })
      if (error) throw error
      return json(data.status === 'ok' ? { ...data, token } : data)
    }
    if (body?.action === 'sync' || body?.action === 'unlink') {
      const token = String(body.token ?? '')
      if (!SECRET_RE.test(token)) return json({ error: 'unlinked' }, 401)
      const hash = await sha256(token)
      const { data, error } = body.action === 'sync'
        ? await db.rpc('game_sync', { p_token_hash: hash, p: { saves: body.saves, records: body.records, days: body.days, prof: body.prof } })
        : await db.rpc('game_unlink', { p_token_hash: hash })
      if (error) throw error
      // Buổi tập Driving Range: app bản mới gửi kèm range (các dòng đã đổi) và pull (xin buổi tập ghi từ máy khác)
      if (body.action === 'sync' && data.ok && (Array.isArray(body.range) || body.pull)) {
        const rg = await db.rpc('game_range_sync', { p_token_hash: hash, p_rows: body.range ?? [], p_pull: Boolean(body.pull) })
        if (rg.error) throw rg.error
        data.range = rg.data
      }
      // Bài tập Driving Range theo Phân tích thành tích. Lỗi ở đây không được làm hỏng phần đồng bộ; plan = null là chưa mở cho hồ sơ này
      if (body.action === 'sync' && data.ok && body.plan) {
        const sg = await db.rpc('sg_plan_data', { p_token_hash: hash })
        if (sg.error) console.error(sg.error)
        else try { data.plan = sg.data ? planFor(sg.data) : null } catch (e) { console.error(e) }
        // Bảng vàng thử thách tháng: biệt danh và điểm; null là chưa mở cho hồ sơ này
        const bd = await db.rpc('sg_range_board', { p_token_hash: hash })
        if (bd.error) console.error(bd.error)
        else data.board = bd.data
      }
      return json(data, data.error === 'unlinked' ? 401 : data.error === 'too_large' ? 413 : data.error ? 409 : 200)
    }
    return json({ error: 'unknown_action' }, 400)
  } catch (e) {
    console.error(e)
    return json({ error: 'server_error' }, 500)
  }
})
