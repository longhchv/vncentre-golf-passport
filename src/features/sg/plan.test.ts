import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
// @ts-expect-error file dựng sẵn cho Edge Function, không có kiểu
import { planFor as built } from '../../../supabase/functions/_shared/sg-plan.js'
import type { Hole } from './engine'
import { carries, planFor } from './plan'

const read = (f: string) => readFileSync(f, 'utf8')
const hole: Hole = { par: 4, len: 340, pos: [{ lie: 'F', d: 130 }, { lie: 'R', d: 60 }], onGreen: true, fp: 25, putts: 3 }
const row = (c: string, ca: number) => ({ d: '2026-12-30', src: 'mevo', b: 'golf', c, tg: 0, n: 5, h: 0, ca, t0: null, t1: null, dv: null })

describe('Bài tập gửi vào Simulator', () => {
  it('bản cho Edge Function dựng từ đúng mã nguồn hiện tại (sai thì chạy npm run sg-plan)', () => {
    const sum = createHash('sha256').update(['src/features/sg/engine.ts', 'src/features/sg/plan.ts'].map(read).join('\n')).digest('hex').slice(0, 16)
    expect(read('supabase/functions/_shared/sg-plan.js').split('\n')[0]).toContain(sum)
  })
  it('hai bản ra cùng một bài', () => {
    const x = { level: 17, target_hcp: null, rounds: [Array(9).fill(hole)], rows: [row('i7', 118), row('h5', 135), row('i9', 97)], today: '2027-01-01' }
    expect(planFor(x)).toMatchObject({ mode: 'focus', day: '2027-01-01' })
    expect(built(x)).toEqual(planFor(x))
    expect(built({ ...x, rounds: [], rows: [] })).toMatchObject({ mode: 'measure' })
  })
  it('cú cố ý đánh nhẹ vào mục tiêu gần không kéo carry của gậy xuống', () => {
    const rows = [row('sw', 80), { ...row('sw', 42), tg: 40 }, { ...row('sw', 76), tg: 75 }]
    expect(carries(rows, '2027-01-01').get('sw')).toEqual({ n: 10, avg: 78 })
  })
})
