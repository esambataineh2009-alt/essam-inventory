-- Complete cloud persistence tables used by the frontend.
create table if not exists public.organization_settings (
  organization_id uuid primary key references public.organizations(id) on delete cascade,
  store_name text not null,
  currency text not null default 'د.أ',
  default_min_quantity numeric(12,3) not null default 5 check (default_min_quantity >= 0),
  enabled boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.organization_data (
  organization_id uuid primary key references public.organizations(id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

alter table public.organization_settings add column if not exists enabled boolean not null default true;\nalter table public.organization_settings enable row level security;
alter table public.organization_data enable row level security;

drop policy if exists organization_settings_select_member on public.organization_settings;
create policy organization_settings_select_member on public.organization_settings
  for select using (public.is_org_member(organization_id));
drop policy if exists organization_settings_insert_admin on public.organization_settings;
create policy organization_settings_insert_admin on public.organization_settings
  for insert with check (public.has_org_role(organization_id,array['owner','admin']));
drop policy if exists organization_settings_update_admin on public.organization_settings;
create policy organization_settings_update_admin on public.organization_settings
  for update using (public.has_org_role(organization_id,array['owner','admin']))
  with check (public.has_org_role(organization_id,array['owner','admin']));

drop policy if exists organization_data_select_member on public.organization_data;
create policy organization_data_select_member on public.organization_data
  for select using (public.is_org_member(organization_id));
drop policy if exists organization_data_insert_member on public.organization_data;
create policy organization_data_insert_member on public.organization_data
  for insert with check (public.is_org_member(organization_id) and updated_by = auth.uid());
drop policy if exists organization_data_update_member on public.organization_data;
create policy organization_data_update_member on public.organization_data
  for update using (public.is_org_member(organization_id))
  with check (public.is_org_member(organization_id) and updated_by = auth.uid());

grant select, insert, update on public.organization_settings, public.organization_data to authenticated;
