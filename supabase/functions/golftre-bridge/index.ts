// Edge Function: cổng cho lịch tự động của golftre.vncentre.net (tin tức 2 lần/ngày, BXH hằng tuần). Spec 36.
//   POST JSON, header X-Golftre-Key: <khoá> (chỉ mã băm lưu ở app_settings 'golftre.bridge_key_sha256')
//   { action: 'list', kind }                         → { items: [{ slug, data, sort, published }] }
//   { action: 'upsert', items: [{ kind, slug, data, sort?, published? }] } → { ok, count }
//   { action: 'image', name, b64, content_type? }    → { url }  (kho 'golftre', thư mục auto/)
// Logic dữ liệu nằm trong hàm SQL golftre_bridge_* (chỉ service_role gọi được).

import { createClient } from 'npm:@supabase/supabase-js@2'

const MAX_BODY = 6 * 1024 * 1024
const KINDS = new Set(['event', 'face', 'golfer', 'news', 'video', 'sponsor', 'club', 'gallery', 'ranking'])

// Lịch tự động gọi từ Chrome trên máy anh Long (javascript fetch), nên cần CORS; khoá vẫn bắt buộc.
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'content-type, x-golftre-key',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } })
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS })
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  const raw = await req.text()
  if (raw.length > MAX_BODY) return json({ error: 'body_too_large' }, 413)
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } })
  const { data: ok, error: kErr } = await db.rpc('golftre_bridge_check', { p_key: req.headers.get('x-golftre-key') ?? '' })
  if (kErr) return json({ error: 'server_error' }, 500)
  if (!ok) return json({ error: 'unauthorized' }, 401)

  let body: Record<string, unknown>
  try {
    body = JSON.parse(raw)
  } catch {
    return json({ error: 'invalid_json' }, 400)
  }
  try {
    if (body.action === 'list') {
      const kind = String(body.kind ?? '')
      if (!KINDS.has(kind)) return json({ error: 'invalid_kind' }, 400)
      const { data, error } = await db.rpc('golftre_bridge_list', { p_kind: kind })
      if (error) throw error
      return json({ items: data })
    }
    if (body.action === 'upsert') {
      const items = Array.isArray(body.items) ? body.items : []
      if (!items.length || items.length > 500) return json({ error: 'invalid_items' }, 400)
      for (const it of items as Record<string, unknown>[]) {
        if (!KINDS.has(String(it?.kind)) || !it?.slug || typeof it?.data !== 'object' || Array.isArray(it?.data)) return json({ error: 'invalid_item' }, 400)
      }
      const { data, error } = await db.rpc('golftre_bridge_upsert', { p: { items } })
      if (error) return json({ error: error.message.split(':')[0].trim() }, 400)
      return json(data)
    }
    if (body.action === 'image') {
      const name = String(body.name ?? '')
      if (!/^[a-z0-9][a-z0-9._-]{0,120}\.(jpe?g|png|webp)$/i.test(name)) return json({ error: 'invalid_name' }, 400)
      const type = String(body.content_type ?? (name.endsWith('.png') ? 'image/png' : name.endsWith('.webp') ? 'image/webp' : 'image/jpeg'))
      const bytes = Uint8Array.from(atob(String(body.b64 ?? '')), (c) => c.charCodeAt(0))
      if (!bytes.length) return json({ error: 'empty' }, 400)
      const path = `auto/${name}`
      const { error } = await db.storage.from('golftre').upload(path, bytes, { contentType: type, upsert: true })
      if (error) throw error
      return json({ url: db.storage.from('golftre').getPublicUrl(path).data.publicUrl })
    }
    return json({ error: 'unknown_action' }, 400)
  } catch (e) {
    console.error(e)
    return json({ error: 'server_error' }, 500)
  }
})
