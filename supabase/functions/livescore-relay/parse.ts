// Đọc bảng điểm HTML của Sgolf. Cột được nhận theo tiêu đề (Pos, Player, Over, Thru/Hole), không theo thứ tự cố định.
export type Player = { name: string; pos: string; over: number | null; thru: number | null }

const ENT: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' }

function text(html: string) {
  return html
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&([a-z]+);/gi, (m, n) => ENT[n.toLowerCase()] ?? m)
    .replace(/\s+/g, ' ')
    .trim()
}

export function parseOver(s: string): number | null {
  const t = s.replace(/[−–]/g, '-').replace(/\s/g, '')
  if (/^(E|PAR)$/i.test(t)) return 0
  return /^[+-]?\d{1,3}$/.test(t) ? Number(t) : null
}

export function parseThru(s: string): number | null {
  const t = s.replace(/[\s*]/g, '')
  if (/^(F|FINISH|XONG)$/i.test(t)) return 18
  return /^\d{1,2}$/.test(t) && Number(t) <= 18 ? Number(t) : null
}

export function parseBoard(html: string): Player[] {
  const rows = html.replace(/<(script|style)\b[\s\S]*?<\/\1>/gi, '').split(/<tr\b/i).slice(1)
  let col = { pos: 0, name: 1, over: -1, thru: -1 }
  const out: Player[] = []
  const seen = new Set<string>()
  for (const r of rows) {
    const cells = [...r.matchAll(/<t[dh]\b[^>]*>([\s\S]*?)(?=<t[dh]\b|<\/t[dh]>|<\/tr>|$)/gi)].map((m) => text(m[1]))
    const head = cells.map((c) => c.toLowerCase())
    if (head.includes('player')) {
      col = {
        pos: head.indexOf('pos'),
        name: head.indexOf('player'),
        over: head.indexOf('over'),
        thru: head.findIndex((h) => /^(thru|hole|holes|hố)$/.test(h)),
      }
      continue
    }
    if (!/^[^>]*class="[^"]*\brow\b/i.test(r)) continue // bỏ hàng thẻ điểm chi tiết (tr-score)
    const name = cells[col.name] ?? ''
    if (!name || seen.has(name)) continue
    seen.add(name)
    out.push({
      name,
      pos: cells[col.pos] ?? '',
      over: col.over < 0 ? null : parseOver(cells[col.over] ?? ''),
      thru: col.thru < 0 ? null : parseThru(cells[col.thru] ?? ''),
    })
  }
  return out
}
