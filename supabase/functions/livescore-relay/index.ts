// Edge Function: trạm đọc live score cho màn LED "Cuộc đua live score" (giải trẻ, trang golftre.vn).
//   GET → { updated, stale, players: [{ name, pos, over, thru }] }
// Chỉ đọc đúng các giải trong EVENTS từ trang công khai của Sgolf, không nhận địa chỉ từ bên ngoài,
// không dùng CSDL hay khoá bí mật. Nhiều màn hình cùng gọi thì Sgolf vẫn chỉ nhận tối đa 1 lượt mỗi TTL.
import { parseBoard, type Player } from './parse.ts'

const EVENTS: Record<string, string> = {
  vjc27: 'https://sgolf.vn/livescore/dataLiveStroke/347',
}
const TTL = 20_000
const MAX_BODY = 3 * 1024 * 1024
const cache = new Map<string, { at: number; players: Player[] }>()
const running = new Map<string, Promise<void>>()

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'content-type',
  'Access-Control-Allow-Methods': 'GET, OPTIONS',
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
  })
}

async function refresh(id: string) {
  const res = await fetch(EVENTS[id], {
    headers: { 'User-Agent': 'golftre.vn live score (VN Centre)' },
    signal: AbortSignal.timeout(8000),
  })
  if (!res.ok) throw new Error(`upstream ${res.status}`)
  const html = await res.text()
  if (html.length > MAX_BODY) throw new Error('upstream too large')
  cache.set(id, { at: Date.now(), players: parseBoard(html) })
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS })
  if (req.method !== 'GET') return json({ error: 'method_not_allowed' }, 405)
  const id = new URL(req.url).searchParams.get('event') ?? 'vjc27'
  if (!Object.hasOwn(EVENTS, id)) return json({ error: 'unknown_event' }, 404)

  let failed = false
  if (Date.now() - (cache.get(id)?.at ?? 0) >= TTL) {
    if (!running.has(id)) running.set(id, refresh(id).finally(() => running.delete(id)))
    try {
      await running.get(id)
    } catch (e) {
      failed = true
      console.error('livescore-relay', id, String(e))
    }
  }
  const c = cache.get(id)
  if (!c) return json({ error: 'upstream_unavailable' }, 502)
  return json({ updated: new Date(c.at).toISOString(), stale: failed, players: c.players })
})
