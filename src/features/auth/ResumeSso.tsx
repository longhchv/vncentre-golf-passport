import { useEffect } from 'react'
import { useLocation, useNavigate } from 'react-router'
import { useAuth } from '@/auth/AuthProvider'
import { pendingSso } from './loginLink'

// Những màn đang tự xử lý việc đi tiếp sau đăng nhập: không chen ngang
const SKIP = ['/sso', '/login', '/signup', '/welcome', '/claim-children', '/vao', '/reset-password', '/forgot-password']

/**
 * Đã đăng nhập mà còn yêu cầu "Đăng nhập bằng VN Centre" đang dở (ví dụ đăng nhập Google xong bị đưa về trang chủ,
 * hay vào màn chọn quyền HLV/phụ huynh) → đưa về /sso để quay lại đúng trang ngoài đã gửi sang.
 */
export function ResumeSso() {
  const { session, loading } = useAuth()
  const location = useLocation()
  const navigate = useNavigate()
  useEffect(() => {
    if (loading || !session) return
    if (SKIP.some((p) => location.pathname === p || location.pathname.startsWith(p + '/'))) return
    const path = pendingSso()
    if (path) navigate(path, { replace: true })
  }, [session, loading, location.pathname, navigate])
  return null
}
