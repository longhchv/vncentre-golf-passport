import { describe, expect, it } from 'vitest'
import { buildClaimCardsHtml, chunk, formatClaimCode, pickPrintable, type ClaimCardText } from './printClaimCards'

const row = (name: string, extra: Partial<{ used: boolean; has_dob: boolean; claim_code: string }> = {}) => ({
  full_name: name, grade_class: '2A3', claim_code: extra.claim_code ?? 'ABCD2345', used: extra.used ?? false, has_dob: extra.has_dob ?? true,
})

const text: ClaimCardText = {
  brand: 'Golf Passport', sub: 'VN Centre', badge: 'CLB Golf', hook: 'Bố mẹ quét để xem điểm và kết quả', hookMark: 'điểm và kết quả',
  backTitle: 'Kết nối trong 2 phút', steps: [{ title: 'Mở camera', body: 'Không dùng Zalo' }], done: 'Xong!', nextTime: 'Lần sau', help: 'Hỗ trợ',
  cut: 'Cắt theo nét đứt', docTitle: 'Phiếu',
}

describe('pickPrintable', () => {
  it('bỏ bạn đã kích hoạt và báo bạn thiếu ngày sinh', () => {
    const r = pickPrintable([row('A'), row('B', { used: true }), row('C', { has_dob: false })])
    expect(r.print.map((x) => x.full_name)).toEqual(['A'])
    expect(r.missingDob).toEqual(['C'])
  })
  it('in cả bạn đã kích hoạt khi bật công tắc', () => {
    expect(pickPrintable([row('A'), row('B', { used: true })], true).print).toHaveLength(2)
  })
})

describe('chunk / formatClaimCode', () => {
  it('chia 4 phiếu một tờ', () => {
    expect(chunk([1, 2, 3, 4, 5], 4)).toEqual([[1, 2, 3, 4], [5]])
  })
  it('mã 8 ký tự có gạch giữa', () => {
    expect(formatClaimCode('ABCD2345')).toBe('ABCD-2345')
  })
})

describe('buildClaimCardsHtml', () => {
  it('5 bạn → 2 tờ trước + 2 tờ sau, QR trỏ đúng mã, tên được escape', async () => {
    const html = await buildClaimCardsHtml(
      [row('Nguyễn <An>'), row('B', { claim_code: 'WXYZ6789' }), row('C'), row('D'), row('E')],
      { baseUrl: 'https://app.vncentre.net', className: 'CLB Golf', schoolName: 'Vinschool Harmony', text, lang: 'vi' },
    )
    expect(html.match(/class="sheet"/g)).toHaveLength(4)
    expect(html).toContain('Nguyễn &lt;An&gt;')
    expect(html).toContain('WXYZ-6789')
    expect(html).toContain('<em>điểm và kết quả</em>')
    expect(html.match(/<svg/g)).toHaveLength(5)
  })
})
