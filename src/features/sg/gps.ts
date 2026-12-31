import { useCallback, useEffect, useRef, useState } from 'react'
import type { Hole, Pos, Pt } from './engine'

/** Đo từng cú bằng GPS của điện thoại: chấm điểm đánh, chấm chỗ bóng dừng, chấm cờ. Chỉ ghi vị trí lúc người dùng bấm. */
export const CLUBS = ['Driver', '3W', '5W', '7W', '3H', '4H', '5H', '6H', '3i', '4i', '5i', '6i', '7i', '8i', '9i', 'PW', 'GW', 'SW', 'LW', 'Putter']
/** Sai số trên mức này thì nhắc chấm lại (mét). */
export const WEAK = 15

const rad = (x: number) => (x * Math.PI) / 180
/** Khoảng cách đường thẳng giữa hai điểm, yard. */
export function yards(a: Pt, b: Pt) {
  const s = Math.sin(rad(b.y - a.y) / 2) ** 2 + Math.cos(rad(a.y)) * Math.cos(rad(b.y)) * Math.sin(rad(b.x - a.x) / 2) ** 2
  return (2 * 6371008.8 * Math.asin(Math.min(1, Math.sqrt(s)))) / 0.9144
}

/** Điểm xuất phát của cú i (0 = phát bóng). Đánh lại từ tee thì lấy điểm tee. */
export const startPt = (h: Hole, i: number): Pt | undefined => (i === 0 ? h.g : h.pos[i - 1]?.g ?? (h.pos[i - 1]?.lie === 'T' ? h.g : undefined))
/** Độ dài đo được của cú i, yard; null nếu thiếu điểm, hoặc cú mất bóng phải đánh lại từ tee. */
export function shotYards(h: Hole, i: number): number | null {
  const a = startPt(h, i)
  const nx = h.pos[i]
  const b = nx ? (nx.lie === 'T' ? undefined : nx.g) : h.onGreen ? h.gg : h.onGreen === false ? h.pin : undefined
  return a && b ? Math.round(yards(a, b)) : null
}
export const clubOf = (h: Hole, i: number) => (i === 0 ? h.c : h.pos[i - 1]?.c)

/** Đã chấm cờ: tự điền "còn cách cờ" và chiều dài hố cho ô còn trống. Số gõ tay luôn được giữ. */
export function fillFromPin(h: Hole): Hole {
  const pin = h.pin
  const to = (g: Pt) => Math.max(1, Math.round(yards(g, pin!)))
  const len = h.len != null && !h.lenA ? h.len : pin && h.g ? to(h.g) : h.lenA ? null : h.len
  const auto = h.len == null || h.lenA ? len != null : false
  const pos = h.pos.map((p): Pos => {
    if (p.lie === 'T') return { ...p, d: len }
    if (p.d != null && !p.a) return p
    return pin && p.g ? { ...p, d: to(p.g), a: 1 } : { ...p, d: null, a: undefined }
  })
  return { ...h, len, lenA: auto ? 1 : undefined, pos }
}

export interface ClubStat { club: string; n: number; avg: number; max: number }
/** Cự ly từng gậy từ các cú đo GPS; bỏ cú bị phạt vì điểm thả bóng không phải chỗ bóng dừng. */
export function clubStats(holes: Hole[]): ClubStat[] {
  const m = new Map<string, number[]>()
  for (const h of holes) for (let i = 0; i <= h.pos.length; i++) {
    const c = clubOf(h, i)
    const y = shotYards(h, i)
    if (c && y != null && y > 0 && !h.pos[i]?.pen) m.set(c, [...(m.get(c) ?? []), y])
  }
  return CLUBS.filter((c) => m.has(c)).map((club) => { const v = m.get(club)!; return { club, n: v.length, avg: Math.round(v.reduce((a, b) => a + b, 0) / v.length), max: Math.max(...v) } })
}

const KEY = 'gp-sg-gps'
export type GpsError = 'denied' | 'none' | 'off'
type Sample = Pt & { at: number }
const FRESH = 4000

/** Bật thì theo dõi vị trí liên tục (chỉ khi màn hình nhập vòng đang mở); take() lấy mẫu chính xác nhất trong 4 giây gần nhất. */
export function useGps() {
  const [on, setOnState] = useState(() => { try { return localStorage.getItem(KEY) === '1' } catch { return false } })
  const [now, setNow] = useState<Pt | null>(null)
  const [error, setError] = useState<GpsError | null>(null)
  const samples = useRef<Sample[]>([])
  const latest = useRef<Sample | null>(null)
  const setOn = (v: boolean) => { setError(null); setOnState(v); try { localStorage.setItem(KEY, v ? '1' : '0') } catch { /* chỉ nhớ trong phiên */ } }

  const add = useCallback(({ coords: c }: GeolocationPosition) => {
    const s: Sample = { y: +c.latitude.toFixed(6), x: +c.longitude.toFixed(6), e: Math.round(c.accuracy), at: Date.now() }
    samples.current = [...samples.current.filter((o) => s.at - o.at < FRESH), s]
    latest.current = s
    setError(null)
    setNow({ y: s.y, x: s.x, e: s.e })
  }, [])

  useEffect(() => {
    if (!on) { samples.current = []; latest.current = null; setNow(null); return }
    const geo = navigator.geolocation
    if (!geo) { setError('off'); return }
    let id: number | null = null
    const stop = () => { if (id != null) geo.clearWatch(id); id = null }
    const start = () => {
      stop()
      id = geo.watchPosition(add, (e) => { setNow(null); setError(e.code === 1 ? 'denied' : 'none') }, { enableHighAccuracy: true, maximumAge: 0, timeout: 20000 })
    }
    // iPhone hay ngừng gửi vị trí sau khi khoá máy: quay lại app thì theo dõi lại từ đầu
    const vis = () => { if (document.visibilityState === 'visible') { samples.current = []; latest.current = null; setNow(null); start() } else stop() }
    start()
    document.addEventListener('visibilitychange', vis)
    return () => { stop(); document.removeEventListener('visibilitychange', vis) }
  }, [on, add])

  const take = useCallback(async (): Promise<Pt | null> => {
    const best = () => samples.current.filter((s) => Date.now() - s.at < FRESH).sort((a, b) => a.e - b.e)[0]
    // Đứng yên thì máy có thể không gửi vị trí mới: hỏi thẳng một lần
    if (!best()) await new Promise<void>((ok) => {
      if (!navigator.geolocation) { ok(); return }
      navigator.geolocation.getCurrentPosition((p) => { add(p); ok() }, () => ok(), { enableHighAccuracy: true, maximumAge: 1000, timeout: 6000 })
    })
    const s = best()
    if (s) return { y: s.y, x: s.x, e: s.e }
    // Vẫn không có: dùng vị trí gần nhất trong 30 giây; cũ quá 10 giây thì coi như sai số lớn để nhắc chấm lại
    const old = latest.current
    const age = old ? Date.now() - old.at : Infinity
    return old && age < 30000 ? { y: old.y, x: old.x, e: age > 10000 ? Math.max(old.e, WEAK + 1) : old.e } : null
  }, [add])
  return { on, setOn, now, error, take }
}
