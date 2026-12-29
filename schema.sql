-- Mr Saint CRM database schema (Supabase PostgreSQL)
create extension if not exists pgcrypto;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_mr_saint_admin()
returns boolean language sql stable security definer
set search_path = public
as $$ select exists(select 1 from public.admin_users where user_id = auth.uid()); $$;

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  full_name text not null check (char_length(full_name) between 1 and 120),
  email text not null unique,
  phone text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  customer_id uuid not null references public.customers(id),
  status text not null default 'new' check (status in ('new','processing','completed','cancelled')),
  payment_status text not null default 'not_connected' check (payment_status in ('not_connected','pending','paid','failed','refunded')),
  currency char(3) not null default 'ZAR',
  total_amount numeric(12,2) not null check (total_amount >= 0),
  notes text,
  checkout_token uuid not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists orders_created_at_idx on public.orders(created_at desc);
create index if not exists orders_customer_id_idx on public.orders(customer_id);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id text not null,
  product_name text not null,
  unit_price numeric(12,2) not null check (unit_price >= 0),
  quantity integer not null check (quantity between 1 and 50),
  line_total numeric(12,2) generated always as (unit_price * quantity) stored
);
create index if not exists order_items_order_id_idx on public.order_items(order_id);

-- Empty until a real transaction is confirmed or an administrator records one.
-- Never store card numbers, CVVs, PINs, passwords or banking credentials here.
create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  provider text not null,
  provider_reference text,
  amount numeric(12,2) not null check (amount >= 0),
  currency char(3) not null default 'ZAR',
  status text not null check (status in ('pending','successful','failed','refunded')),
  recorded_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists payment_transactions_order_id_idx on public.payment_transactions(order_id);

alter table public.admin_users enable row level security;
alter table public.customers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.payment_transactions enable row level security;

drop policy if exists "Admins can read admin list" on public.admin_users;
create policy "Admins can read admin list" on public.admin_users for select to authenticated using (public.is_mr_saint_admin());
drop policy if exists "Admins manage customers" on public.customers;
create policy "Admins manage customers" on public.customers for all to authenticated using (public.is_mr_saint_admin()) with check (public.is_mr_saint_admin());
drop policy if exists "Admins manage orders" on public.orders;
create policy "Admins manage orders" on public.orders for all to authenticated using (public.is_mr_saint_admin()) with check (public.is_mr_saint_admin());
drop policy if exists "Admins manage order items" on public.order_items;
create policy "Admins manage order items" on public.order_items for all to authenticated using (public.is_mr_saint_admin()) with check (public.is_mr_saint_admin());
drop policy if exists "Admins manage payment transactions" on public.payment_transactions;
create policy "Admins manage payment transactions" on public.payment_transactions for all to authenticated using (public.is_mr_saint_admin()) with check (public.is_mr_saint_admin());

-- No public table access. Public checkout writes only through the create-order Edge Function.
revoke all on public.admin_users, public.customers, public.orders, public.order_items, public.payment_transactions from anon;
grant select on public.customers, public.orders, public.order_items, public.payment_transactions to authenticated;
grant update on public.orders to authenticated;
grant select on public.admin_users to authenticated;
