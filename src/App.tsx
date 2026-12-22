import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import type { Session } from '@supabase/supabase-js'
import { supabase, isConfigured } from './supabase'
import { toggleTheme } from './theme'

const MODULES = [
  { icon: '📇', title: '个人档案', desc: '家庭成员的资料、生日与合影。', tone: 'var(--accent-soft)' },
  { icon: '✨', title: '我的积分', desc: '记录每一次贡献，积分可兑换心意。', tone: 'var(--gold-soft)' },
  { icon: '📝', title: '家庭动态', desc: '分享近况，家里的小事都值得记录。', tone: 'var(--jade-soft)' },
  { icon: '✅', title: '习惯打卡', desc: '早睡、阅读、运动，一起坚持。', tone: 'var(--accent-soft)' },
  { icon: '📅', title: '家庭计划', desc: '出行、聚会与重要日程安排。', tone: 'var(--gold-soft)' },
  { icon: '🛒', title: '采购清单', desc: ' groceries 共享，谁买都清楚。', tone: 'var(--jade-soft)' },
]

function Header({ session }: { session: Session | null }) {
  return (
    <header className="site-header">
      <div className="wrap header-inner">
        <a className="brand" href="https://boyajv.github.io/">
          <span className="brand-mark">博</span>
          <span className="brand-name">博雅居<span className="brand-sub">MEMBER SPACE</span></span>
        </a>
        <div className="header-actions">
          <a className="nav-link" href="https://boyajv.github.io/">返回门户</a>
          {session && <span className="nav-link">{session.user.email}</span>}
          <button className="icon-btn" onClick={toggleTheme} aria-label="切换深浅色">◐</button>
        </div>
      </div>
    </header>
  )
}

function Footer() {
  return (
    <footer className="site-footer">
      <div className="wrap footer-inner">
        <span>博雅居 · 家人空间</span>
        <span>家的每一件小事，都值得被好好收藏</span>
      </div>
    </footer>
  )
}

function AuthCard() {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [mode, setMode] = useState<'login' | 'register'>('login')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!supabase) return
    setBusy(true)
    setError('')
    const result = mode === 'login'
      ? await supabase.auth.signInWithPassword({ email, password })
      : await supabase.auth.signUp({ email, password })
    if (result.error) setError(result.error.message)
    setBusy(false)
  }

  return (
    <div className="card auth-card">
      <h2>{mode === 'login' ? '欢迎回家' : '加入博雅居'}</h2>
      <p className="hint">{mode === 'login' ? '用家庭账号登录，进入你的空间。' : '用邮箱注册，等管理员确认后即可进入。'}</p>
      {error && <div className="err">{error}</div>}
      <form onSubmit={submit}>
        <div className="field">
          <label htmlFor="email">邮箱</label>
          <input id="email" type="email" value={email} onChange={e => setEmail(e.target.value)} required autoComplete="email" />
        </div>
        <div className="field">
          <label htmlFor="password">密码</label>
          <input id="password" type="password" value={password} onChange={e => setPassword(e.target.value)} required minLength={6} autoComplete="current-password" />
        </div>
        <button className="btn btn-primary" type="submit" disabled={busy}>
          {busy ? '请稍候…' : mode === 'login' ? '登录' : '注册'}
        </button>
      </form>
      <div className="switch">
        {mode === 'login' ? '还没有账号？' : '已经有账号？'}{' '}
        <button onClick={() => { setMode(mode === 'login' ? 'register' : 'login'); setError('') }}>
          {mode === 'login' ? '去注册' : '去登录'}
        </button>
      </div>
    </div>
  )
}

function ModuleGrid() {
  return (
    <div className="grid">
      {MODULES.map(m => (
        <div className="tile" key={m.title}>
          <div className="ico" style={{ background: m.tone }}>{m.icon}</div>
          <h3>{m.title}</h3>
          <p>{m.desc}</p>
          <span className="soon">即将开放</span>
        </div>
      ))}
    </div>
  )
}

export default function App() {
  const [session, setSession] = useState<Session | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    if (!supabase) { setLoading(false); return }
    supabase.auth.getSession().then(({ data }) => { setSession(data.session); setLoading(false) })
    const { data: { subscription } } = supabase.auth.onAuthStateChange((_e, s) => setSession(s))
    return () => subscription.unsubscribe()
  }, [])

  async function signOut() {
    await supabase?.auth.signOut()
  }

  const email = session?.user.email ?? ''

  return (
    <>
      <Header session={session} />
      <main>
        <section className="sub-hero">
          <div className="wrap">
            <span className="eyebrow">Member Space · 家人空间</span>
            <h1>欢迎回到博雅居</h1>
            <p>这里属于家里的每一个人。你的档案、积分、动态和日常，都会慢慢在这里安家。</p>
          </div>
        </section>

        {!isConfigured && (
          <section className="section">
            <div className="wrap">
              <div className="notice">
                <span className="dot" />
                <div>
                  <strong>空间骨架已就绪，数据服务待接入。</strong>
                  管理员在 Supabase 创建项目并填入密钥后，登录功能会自动启用。现在可以先看看这里会长出什么。
                </div>
              </div>
            </div>
          </section>
        )}

        {isConfigured && !loading && !session && (
          <section className="section"><div className="wrap"><AuthCard /></div></section>
        )}

        {isConfigured && session && (
          <section className="section">
            <div className="wrap">
              <div className="card user-bar">
                <div className="user-meta">
                  <div className="avatar">{email.charAt(0).toUpperCase() || '家'}</div>
                  <div>
                    <h2>{email.split('@')[0]}</h2>
                    <p>{email} · 家庭成员</p>
                  </div>
                </div>
                <button className="btn-ghost" onClick={signOut}>退出登录</button>
              </div>
            </div>
          </section>
        )}

        <section className="section">
          <div className="wrap">
            <div style={{ marginBottom: 18 }}>
              <span className="eyebrow">Planned · 规划能力</span>
              <h2 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, margin: '6px 0 0' }}>这里会长出什么</h2>
            </div>
            <ModuleGrid />
          </div>
        </section>
      </main>
      <Footer />
    </>
  )
}
