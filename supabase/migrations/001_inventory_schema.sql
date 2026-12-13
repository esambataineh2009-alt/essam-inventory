-- Supabase schema starter for Essam Inventory
-- Apply only to the dedicated inventory project after reviewing it.
create extension if not exists pgcrypto;

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  owner_id uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table if not exists public.organization_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'staff' check (role in ('owner','admin','manager','cashier','staff')),
  created_at timestamptz not null default now(),
  unique (organization_id,user_id)
);

create or replace function public.is_org_member(org_id uuid)
returns boolean language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.organization_members m
    where m.organization_id = org_id and m.user_id = auth.uid()
  );
$$;

create or replace function public.has_org_role(org_id uuid, allowed_roles text[])
returns boolean language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.organization_members m
    where m.organization_id = org_id and m.user_id = auth.uid()
      and m.role = any(allowed_roles)
  );
$$;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  barcode text,
  category text,
  cost numeric(12,3) not null default 0 check (cost >= 0),
  price numeric(12,3) not null default 0 check (price >= 0),
  quantity numeric(12,3) not null default 0 check (quantity >= 0),
  min_quantity numeric(12,3) not null default 5 check (min_quantity >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, barcode)
);

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  phone text,
  opening_balance numeric(12,3) not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.suppliers (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  phone text,
  opening_balance numeric(12,3) not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  invoice_no text not null,
  customer_id uuid references public.customers(id) on delete set null,
  sale_date date not null default current_date,
  payment_method text not null default 'cash' check (payment_method in ('cash','card','credit')),
  total numeric(12,3) not null default 0 check (total >= 0),
  paid numeric(12,3) not null default 0 check (paid >= 0),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (organization_id,invoice_no)
);
create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  sale_id uuid not null references public.sales(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity numeric(12,3) not null check (quantity > 0),
  unit_cost numeric(12,3) not null default 0 check (unit_cost >= 0),
  unit_price numeric(12,3) not null default 0 check (unit_price >= 0),
  line_total numeric(12,3) not null check (line_total >= 0)
);
create table if not exists public.purchases (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  reference_no text,
  supplier_id uuid references public.suppliers(id) on delete set null,
  purchase_date date not null default current_date,
  total numeric(12,3) not null default 0 check (total >= 0),
  paid numeric(12,3) not null default 0 check (paid >= 0),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.purchase_items (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  purchase_id uuid not null references public.purchases(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity numeric(12,3) not null check (quantity > 0),
  unit_cost numeric(12,3) not null default 0 check (unit_cost >= 0),
  line_total numeric(12,3) not null check (line_total >= 0)
);
create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  description text not null,
  amount numeric(12,3) not null check (amount > 0),
  expense_date date not null default current_date,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

-- Enable tenant isolation on every business table.
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.products enable row level security;
alter table public.customers enable row level security;
alter table public.suppliers enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.purchases enable row level security;
alter table public.purchase_items enable row level security;
alter table public.expenses enable row level security;

drop policy if exists organizations_select_member on public.organizations;
create policy organizations_select_member on public.organizations for select
using (public.is_org_member(id) or owner_id = auth.uid());
drop policy if exists organizations_insert_owner on public.organizations;
create policy organizations_insert_owner on public.organizations for insert
with check (owner_id = auth.uid());

drop policy if exists members_select_self_or_admin on public.organization_members;
create policy members_select_self_or_admin on public.organization_members for select
using (user_id = auth.uid() or public.has_org_role(organization_id,array['owner','admin']));
drop policy if exists members_insert_owner_admin on public.organization_members;
create policy members_insert_owner_admin on public.organization_members for insert
with check (
  (user_id = auth.uid() and role = 'owner' and exists (
    select 1 from public.organizations o where o.id = organization_id and o.owner_id = auth.uid()
  ))
  or public.has_org_role(organization_id,array['owner','admin'])
);
drop policy if exists members_update_owner_admin on public.organization_members;
create policy members_update_owner_admin on public.organization_members for update
using (public.has_org_role(organization_id,array['owner','admin']))
with check (public.has_org_role(organization_id,array['owner','admin']));
drop policy if exists members_delete_owner_admin on public.organization_members;
create policy members_delete_owner_admin on public.organization_members for delete
using (public.has_org_role(organization_id,array['owner','admin']) and user_id <> auth.uid());

-- Scoped access policies. Role-sensitive writes are expanded in app-level policies later.
do $$
declare t text;
begin
  foreach t in array array['products','customers','suppliers','sales','sale_items','purchases','purchase_items','expenses'] loop
    execute format('drop policy if exists tenant_select on public.%I',t);
    execute format('create policy tenant_select on public.%I for select using (public.is_org_member(organization_id))',t);
    execute format('drop policy if exists tenant_insert on public.%I',t);
    execute format('create policy tenant_insert on public.%I for insert with check (public.has_org_role(organization_id,array[''owner'',''admin'',''manager'',''cashier'',''staff'']))',t);
    execute format('drop policy if exists tenant_update on public.%I',t);
    execute format('create policy tenant_update on public.%I for update using (public.has_org_role(organization_id,array[''owner'',''admin'',''manager'',''cashier'',''staff''])) with check (public.is_org_member(organization_id))',t);
    execute format('drop policy if exists tenant_delete on public.%I',t);
    execute format('create policy tenant_delete on public.%I for delete using (public.has_org_role(organization_id,array[''owner'',''admin'',''manager'']))',t);
  end loop;
end $$;

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.organizations, public.organization_members,
 public.products, public.customers, public.suppliers, public.sales, public.sale_items,
 public.purchases, public.purchase_items, public.expenses to authenticated;
