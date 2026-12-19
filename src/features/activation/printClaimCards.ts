import QRCode from 'qrcode'

// Spec 37 · KP4 — phiếu kết nối phụ huynh khổ A6 (105 × 148 mm), 4 phiếu trên một tờ A4.
// Mặt trước: câu mời, tên con, lớp, mã QR riêng (trỏ /c/<mã>) và mã chữ. Mặt sau: 3 bước kích hoạt (giống nhau cho mọi phiếu,
// nên in hai mặt không cần căn trái phải). Màu mặc định VN Centre (nâu #3a1f0c, vàng #f1ab50).

export interface ClaimCardRow {
  full_name: string
  grade_class: string | null
  claim_code: string
  used: boolean
  has_dob: boolean
}

export interface ClaimCardText {
  brand: string
  sub: string
  badge: string
  hook: string
  hookMark: string
  backTitle: string
  steps: { title: string; body: string }[]
  done: string
  nextTime: string
  help: string
  cut: string
  docTitle: string
}

export function formatClaimCode(code: string) {
  return code.length === 8 ? `${code.slice(0, 4)}-${code.slice(4)}` : code
}

/** Chọn phiếu cần in: bỏ bạn thiếu ngày sinh (không kích hoạt được — KP-R3); mặc định bỏ bạn đã kích hoạt. */
export function pickPrintable(rows: ClaimCardRow[], includeUsed = false) {
  return {
    print: rows.filter((r) => r.has_dob && (includeUsed || !r.used)),
    missingDob: rows.filter((r) => !r.has_dob && (includeUsed || !r.used)).map((r) => r.full_name),
  }
}

export function chunk<T>(list: T[], size: number): T[][] {
  const out: T[][] = []
  for (let i = 0; i < list.length; i += size) out.push(list.slice(i, i + size))
  return out
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!)

/** Đánh dấu cụm từ cần nhấn trong câu mời (đã escape). */
function markHook(hook: string, mark: string) {
  const h = esc(hook)
  const m = esc(mark)
  return m && h.includes(m) ? h.replace(m, `<em>${m}</em>`) : h
}

export async function buildClaimCardsHtml(rows: ClaimCardRow[], opts: { baseUrl: string; className: string; schoolName?: string | null; text: ClaimCardText; lang: string }) {
  const { text } = opts
  const qrs = await Promise.all(
    rows.map((r) => QRCode.toString(`${opts.baseUrl}/c/${r.claim_code}`, { type: 'svg', margin: 0, errorCorrectionLevel: 'M' })),
  )
  const front = (r: ClaimCardRow, i: number) => `<section class="card">
  <header><div class="brand">${esc(text.brand)}<small>${esc(text.sub)}</small></div><span class="badge">${esc(text.badge)}</span></header>
  <div class="bd">
    <p class="hook">${markHook(text.hook, text.hookMark)}</p>
    <p class="who"><b>${esc(r.full_name)}</b>${esc([r.grade_class, opts.className, opts.schoolName].filter(Boolean).join(' · '))}</p>
    <div class="qrbox"><div class="qr">${qrs[i]}</div><div class="code">${esc(formatClaimCode(r.claim_code))}</div><div class="url">${esc(opts.baseUrl.replace(/^https?:\/\//, ''))}</div></div>
  </div>
</section>`
  const back = `<section class="card">
  <header><div class="brand">${esc(text.backTitle)}</div></header>
  <div class="bd">
    <ol class="steps">${text.steps.map((s, i) => `<li><span class="num">${i + 1}</span><div><b>${esc(s.title)}</b><span>${esc(s.body)}</span></div></li>`).join('')}</ol>
    <p class="done">${esc(text.done)}</p>
    <p class="foot">${esc(text.nextTime)}<br>${esc(text.help)}</p>
  </div>
</section>`
  const pages = chunk(rows.map((r, i) => ({ r, i })), 4)
    .map((group) => {
      const fronts = group.map(({ r, i }) => front(r, i)).join('')
      const backs = group.map(() => back).join('')
      return `<div class="sheet">${fronts}</div><div class="sheet">${backs}</div>`
    })
    .join('')
  return `<!doctype html><html lang="${esc(opts.lang)}"><head><meta charset="utf-8"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@500;700;800&display=swap"><title>${esc(text.docTitle)}</title>
<style>
@page{size:A4;margin:0}
*{box-sizing:border-box}
body{margin:0;font-family:'Be Vietnam Pro',system-ui,sans-serif;color:#1d140c;-webkit-print-color-adjust:exact;print-color-adjust:exact}
.sheet{width:210mm;height:297mm;display:grid;grid-template-columns:105mm 105mm;grid-template-rows:148.5mm 148.5mm;page-break-after:always;break-after:page}
.card{border:0.2mm dashed #b9ab9a;display:flex;flex-direction:column;overflow:hidden;background:#fffdf9}
.card header{background:#3a1f0c;color:#fff;padding:6mm 7mm 5mm;display:flex;justify-content:space-between;align-items:center;gap:4mm}
.brand{font-weight:800;font-size:5.4mm;line-height:1.1}.brand small{display:block;font-weight:500;font-size:3.3mm;opacity:.85}
.badge{background:#f1ab50;color:#1d140c;font-weight:700;font-size:3.2mm;padding:1.2mm 3mm;border-radius:20mm;white-space:nowrap}
.bd{padding:6mm 7mm;display:flex;flex-direction:column;gap:3.5mm;flex:1}
.hook{margin:0;font-size:7.4mm;line-height:1.12;font-weight:800;letter-spacing:-.02em}
.hook em{font-style:normal;background:linear-gradient(transparent 58%,rgba(241,171,80,.7) 58%)}
.who{margin:0;font-size:3.9mm;line-height:1.35}.who b{display:block;font-size:5.6mm;line-height:1.15}
.qrbox{margin:auto auto 0;width:52mm;text-align:center}
.qr{border:1.6mm solid #3a1f0c;border-radius:2.5mm;padding:2mm;background:#fff}.qr svg{display:block;width:100%;height:auto}
.code{font-weight:800;font-size:6mm;letter-spacing:.08em;margin-top:1.5mm}.url{font-size:3.2mm;color:#5b4a3c}
.steps{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:5mm}
.steps li{display:grid;grid-template-columns:9.5mm 1fr;gap:3mm;align-items:start;font-size:4.1mm;line-height:1.38}
.steps b{display:block;font-size:5mm;margin-bottom:.6mm}.steps span{color:#5b4a3c}
.num{width:9.5mm;height:9.5mm;border-radius:50%;background:#f1ab50;color:#1d140c!important;font-weight:800;display:grid;place-items:center;font-size:4.6mm}
.done{margin:1mm 0 0;background:#fcecd6;border-radius:2.5mm;padding:3.5mm 4mm;font-size:4.1mm;line-height:1.38}
.foot{margin:auto 0 0;font-size:3.6mm;color:#5b4a3c;border-top:0.3mm dashed #cdbfae;padding-top:2.5mm}
.hint{font-size:12px;color:#5b4a3c;padding:8px 12px}
@media screen{body{background:#eee}.sheet{margin:12px auto;background:#fff;box-shadow:0 1px 4px rgba(0,0,0,.2)}}
@media print{.hint{display:none}}
</style></head><body>
<p class="hint">${esc(text.cut)}</p>
${pages}
<script>window.onload=function(){(document.fonts&&document.fonts.ready?document.fonts.ready:Promise.resolve()).then(function(){setTimeout(function(){window.print()},300)})}</script></body></html>`
}

/** Mở cửa sổ in. Mở cửa sổ ngay trong lúc bấm (tránh bị chặn popup), rồi mới ghi nội dung. */
export async function openClaimCardsPrint(load: () => Promise<string>): Promise<'ok' | 'blocked'> {
  const w = window.open('', '_blank')
  if (!w) return 'blocked'
  try {
    const html = await load()
    w.document.open()
    w.document.write(html)
    w.document.close()
    return 'ok'
  } catch (e) {
    w.close()
    throw e
  }
}
