# 博雅居 · 家人空间

独立仓库，部署于 https://boyajv.github.io/member/。

## 技术栈
React 19 + Vite + TypeScript + Supabase（免费版）。

## 本地开发
```bash
npm install
cp .env.example .env   # 填入 Supabase URL 与 anon key
npm run dev
```

## 部署
推送到 `main` 分支后，GitHub Actions 自动构建并发布到 GitHub Pages。
Supabase 密钥通过仓库 Secrets 注入（Settings → Secrets and variables → Actions）：
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`

## 数据库
先在 Supabase SQL Editor 执行 `supabase/schema.sql`（见 member 仓库），再在 `profiles` 表中把管理员账号的 `role` 设为 `admin`。
