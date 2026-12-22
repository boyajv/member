-- ============================================================
-- 博雅居 · 家庭系统数据库结构
-- 在 Supabase SQL Editor 中整体执行（可重复执行，安全）
-- ============================================================

-- 0. 工具函数：判断当前用户角色
-- 用 plpgsql 延迟解析函数体，避免建表前引用 profiles 报错
create or replace function public.is_admin()
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  return exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
end;
$$;

create or replace function public.is_member()
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  return exists (
    select 1 from public.profiles
    where id = auth.uid() and role in ('admin', 'member')
  );
end;
$$;

-- 新用户注册时自动建档案（触发器绑定 auth.users）
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, display_name, role)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1)),
    'member'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- ============================================================
-- 1. 成员档案 profiles
-- ============================================================
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null,
  avatar_url text,
  role text not null default 'member' check (role in ('admin', 'member', 'guest')),
  birthday date,
  bio text,
  points integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 唯一成员编号（人类可读，自动生成 BYJ-0001），作为每个用户的稳定标识符
alter table public.profiles add column if not exists member_code text;

create sequence if not exists public.member_code_seq start 1;

create or replace function public.assign_member_code()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.member_code is null or btrim(new.member_code) = '' then
    new.member_code := 'BYJ-' || lpad(nextval('public.member_code_seq')::text, 4, '0');
  end if;
  return new;
end;
$$;

drop trigger if exists on_profile_code on public.profiles;
create trigger on_profile_code
  before insert on public.profiles
  for each row execute function public.assign_member_code();

-- 给历史数据补编号
update public.profiles set member_code = 'BYJ-' || lpad(nextval('public.member_code_seq')::text, 4, '0')
  where member_code is null or btrim(member_code) = '';

alter table public.profiles alter column member_code set not null;
drop index if exists profiles_member_code_key;
create unique index profiles_member_code_key on public.profiles(member_code);

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================
-- 2. 家庭动态 posts
-- ============================================================
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  image_urls text[] default '{}',
  created_at timestamptz not null default now()
);

-- ============================================================
-- 3. 积分流水 points_transactions
-- ============================================================
create table if not exists public.points_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount integer not null,
  reason text not null,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 4. 商城物品 shop_items
-- ============================================================
create table if not exists public.shop_items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  emoji text default '🎁',
  cost integer not null check (cost > 0),
  stock integer not null default -1,
  active boolean not null default true,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 5. 兑换记录 redeem_records
-- ============================================================
create table if not exists public.redeem_records (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.shop_items(id) on delete restrict,
  user_id uuid not null references public.profiles(id) on delete cascade,
  cost integer not null,
  status text not null default 'pending' check (status in ('pending', 'fulfilled', 'cancelled')),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 6. 家庭日程 events
-- ============================================================
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  starts_at timestamptz not null,
  ends_at timestamptz,
  location text,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 7. 任务 tasks
-- ============================================================
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  assignee_id uuid references public.profiles(id),
  due_date date,
  status text not null default 'todo' check (status in ('todo', 'doing', 'done')),
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 8. 采购清单 shopping_lists
-- ============================================================
create table if not exists public.shopping_lists (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.shopping_items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.shopping_lists(id) on delete cascade,
  name text not null,
  quantity text,
  done boolean not null default false,
  added_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- ============================================================
-- 9. 习惯打卡 habits / habit_logs
-- ============================================================
create table if not exists public.habits (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  emoji text default '✅',
  target_per_week integer not null default 7,
  active boolean not null default true,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.habit_logs (
  id uuid primary key default gen_random_uuid(),
  habit_id uuid not null references public.habits(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  done_on date not null default current_date,
  unique (habit_id, user_id, done_on)
);

-- ============================================================
-- 10. 会话与消息 conversations / messages
-- ============================================================
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  name text,
  is_group boolean not null default false,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

-- ============================================================
-- 11. 访客 guests / 来访记录 visits
-- ============================================================
create table if not exists public.guests (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  relation text,
  note text,
  created_at timestamptz not null default now()
);

create table if not exists public.visits (
  id uuid primary key default gen_random_uuid(),
  guest_id uuid not null references public.guests(id) on delete cascade,
  visit_at timestamptz not null default now(),
  note text,
  recorded_by uuid references public.profiles(id)
);

-- ============================================================
-- 12. 积分变动自动同步到 profiles.points
-- ============================================================
create or replace function public.apply_points()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.profiles set points = points + new.amount, updated_at = now()
  where id = new.user_id;
  return new;
end;
$$;

drop trigger if exists on_points_transaction on public.points_transactions;
create trigger on_points_transaction
  after insert on public.points_transactions
  for each row execute function public.apply_points();

-- ============================================================
-- 13. 启用 Row Level Security
-- ============================================================
alter table public.profiles enable row level security;
alter table public.posts enable row level security;
alter table public.points_transactions enable row level security;
alter table public.shop_items enable row level security;
alter table public.redeem_records enable row level security;
alter table public.events enable row level security;
alter table public.tasks enable row level security;
alter table public.shopping_lists enable row level security;
alter table public.shopping_items enable row level security;
alter table public.habits enable row level security;
alter table public.habit_logs enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.guests enable row level security;
alter table public.visits enable row level security;

-- ---- profiles ----
drop policy if exists "profiles_select" on public.profiles;
create policy "profiles_select" on public.profiles for select to authenticated
  using (true);
drop policy if exists "profiles_update_self" on public.profiles;
create policy "profiles_update_self" on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists "profiles_admin_all" on public.profiles;
create policy "profiles_admin_all" on public.profiles for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ---- posts ----
drop policy if exists "posts_select" on public.posts;
create policy "posts_select" on public.posts for select to authenticated using (true);
drop policy if exists "posts_insert" on public.posts;
create policy "posts_insert" on public.posts for insert to authenticated
  with check (author_id = auth.uid());
drop policy if exists "posts_update" on public.posts;
create policy "posts_update" on public.posts for update to authenticated
  using (author_id = auth.uid() or public.is_admin());
drop policy if exists "posts_delete" on public.posts;
create policy "posts_delete" on public.posts for delete to authenticated
  using (author_id = auth.uid() or public.is_admin());

-- ---- points_transactions ----
-- 家庭成员之间积分流水互相可见（家庭透明）
drop policy if exists "points_select" on public.points_transactions;
create policy "points_select" on public.points_transactions for select to authenticated
  using (true);
drop policy if exists "points_admin_insert" on public.points_transactions;
create policy "points_admin_insert" on public.points_transactions for insert to authenticated
  with check (public.is_admin());

-- ---- shop_items ----
drop policy if exists "shop_select" on public.shop_items;
create policy "shop_select" on public.shop_items for select to authenticated
  using (active or public.is_admin());
drop policy if exists "shop_admin_all" on public.shop_items;
create policy "shop_admin_all" on public.shop_items for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ---- redeem_records ----
drop policy if exists "redeem_select" on public.redeem_records;
create policy "redeem_select" on public.redeem_records for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
drop policy if exists "redeem_insert" on public.redeem_records;
create policy "redeem_insert" on public.redeem_records for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists "redeem_admin_update" on public.redeem_records;
create policy "redeem_admin_update" on public.redeem_records for update to authenticated
  using (public.is_admin());

-- ---- events ----
drop policy if exists "events_select" on public.events;
create policy "events_select" on public.events for select to authenticated using (true);
drop policy if exists "events_member_all" on public.events;
create policy "events_member_all" on public.events for all to authenticated
  using (public.is_member()) with check (public.is_member());

-- ---- tasks ----
drop policy if exists "tasks_select" on public.tasks;
create policy "tasks_select" on public.tasks for select to authenticated using (true);
drop policy if exists "tasks_member_all" on public.tasks;
create policy "tasks_member_all" on public.tasks for all to authenticated
  using (public.is_member()) with check (public.is_member());

-- ---- shopping ----
drop policy if exists "shopping_lists_all" on public.shopping_lists;
create policy "shopping_lists_all" on public.shopping_lists for all to authenticated
  using (public.is_member()) with check (public.is_member());
drop policy if exists "shopping_items_all" on public.shopping_items;
create policy "shopping_items_all" on public.shopping_items for all to authenticated
  using (public.is_member()) with check (public.is_member());

-- ---- habits ----
drop policy if exists "habits_select" on public.habits;
create policy "habits_select" on public.habits for select to authenticated using (true);
drop policy if exists "habits_admin_all" on public.habits;
create policy "habits_admin_all" on public.habits for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists "habit_logs_select" on public.habit_logs;
create policy "habit_logs_select" on public.habit_logs for select to authenticated using (true);
drop policy if exists "habit_logs_insert" on public.habit_logs;
create policy "habit_logs_insert" on public.habit_logs for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists "habit_logs_delete" on public.habit_logs;
create policy "habit_logs_delete" on public.habit_logs for delete to authenticated
  using (user_id = auth.uid());

-- ---- conversations ----
drop policy if exists "conv_select" on public.conversations;
create policy "conv_select" on public.conversations for select to authenticated
  using (exists (select 1 from public.conversation_members m
    where m.conversation_id = id and m.user_id = auth.uid()));
drop policy if exists "conv_insert" on public.conversations;
create policy "conv_insert" on public.conversations for insert to authenticated
  with check (created_by = auth.uid());
drop policy if exists "conv_members_select" on public.conversation_members;
create policy "conv_members_select" on public.conversation_members for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
drop policy if exists "conv_members_insert" on public.conversation_members;
create policy "conv_members_insert" on public.conversation_members for insert to authenticated
  with check (public.is_admin() or user_id = auth.uid());

-- ---- messages ----
drop policy if exists "messages_select" on public.messages;
create policy "messages_select" on public.messages for select to authenticated
  using (exists (select 1 from public.conversation_members m
    where m.conversation_id = conversation_id and m.user_id = auth.uid()));
drop policy if exists "messages_insert" on public.messages;
create policy "messages_insert" on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and exists (
    select 1 from public.conversation_members m
    where m.conversation_id = conversation_id and m.user_id = auth.uid()
  ));

-- ---- guests / visits ----
drop policy if exists "guests_all" on public.guests;
create policy "guests_all" on public.guests for all to authenticated
  using (public.is_member()) with check (public.is_member());
drop policy if exists "visits_all" on public.visits;
create policy "visits_all" on public.visits for all to authenticated
  using (public.is_member()) with check (public.is_member());

-- ============================================================
-- 14. 成员自助修改昵称（RPC，前端直接调用，走自身 RLS）
-- ============================================================
create or replace function public.update_my_profile(p_display_name text)
returns public.profiles
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_name text := btrim(p_display_name);
begin
  if v_name is null or length(v_name) < 1 or length(v_name) > 24 then
    raise exception '昵称长度需在 1–24 个字符之间';
  end if;
  update public.profiles
     set display_name = v_name, updated_at = now()
   where id = auth.uid();
  if not found then
    raise exception '未找到当前用户的档案';
  end if;
  return (select * from public.profiles where id = auth.uid());
end;
$$;

revoke all on function public.update_my_profile(text) from public;
grant execute on function public.update_my_profile(text) to authenticated;

-- ============================================================
-- 说明：修改账号密码 / 邮箱
-- ------------------------------------------------------------
-- 密码属于 Supabase Auth 的核心凭据，不允许也不应该由 SQL 直接改。
-- 前端用官方 SDK 即可（用户需处于登录态）：
--   await supabase.auth.updateUser({ password: newPassword })
--   await supabase.auth.updateUser({ email: newEmail })
-- 如需「管理员重置他人密码」，走 Supabase 后台 Users 页或 Admin API
-- （service_role），不要在浏览器里暴露 service_role key。
-- 每个用户的稳定标识符 = profiles.id（UUID，等于 auth.users.id），
-- 另有人类可读的 member_code（BYJ-0001），两者都不可由用户自行修改。
-- ============================================================

-- ============================================================
-- 完成。下一步：
-- 1. 在 Authentication > Users 添加 4 位家庭成员
-- 2. 把爸妈的 profiles.role 改为 'admin'
-- 3. 在 Supabase 设置里拿到 URL 与 anon key，填入两个仓库的 Secrets
-- 4. 前端改昵称调用 update_my_profile()；改密码调用 auth.updateUser()
-- ============================================================
