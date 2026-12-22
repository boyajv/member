import { createClient } from '@supabase/supabase-js'

// 默认连接博雅居家庭项目；CI 可用 Secrets 覆盖（非敏感 publishable key，权限由 Supabase RLS 保证）
const url = (import.meta.env.VITE_SUPABASE_URL as string | undefined) || 'https://dqenmblkznxpdoqwecna.supabase.co'
const key = (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined) || 'sb_publishable_X0DqHDPvuNSawbNEy9gViA_qLwjYtSS'

export const isConfigured = Boolean(url && key)
export const supabase = isConfigured ? createClient(url!, key!) : null
