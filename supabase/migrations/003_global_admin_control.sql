-- Global administration control; guarded server-side by the authorized JWT email.
create table if not exists public.global_app_control (
  id boolean primary key default true check (id = true),
  enabled boolean not null default true,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
insert into public.global_app_control(id,enabled) values(true,true) on conflict(id) do nothing;
alter table public.global_app_control enable row level security;
revoke all on public.global_app_control from anon, authenticated;
create or replace function public.is_global_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select lower(coalesce(auth.jwt()->>'email','')) = 'esambataineh2002@gmail.com' $$;
create or replace function public.global_admin_state()
returns jsonb language plpgsql security definer set search_path = public, auth
as $$
declare out jsonb;
begin
 if not public.is_global_admin() then raise exception 'غير مصرح: صلاحية المدير العام مطلوبة'; end if;
 select jsonb_build_object('enabled',(select enabled from public.global_app_control where id=true),'stores',(select count(*) from public.organizations),
 'organizations',coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'name',o.name,'owner_id',o.owner_id,'owner_email',(select u.email from auth.users u where u.id=o.owner_id),'enabled',coalesce(s.enabled,true),'created_at',o.created_at) order by o.created_at desc) from public.organizations o left join public.organization_settings s on s.organization_id=o.id),'[]'::jsonb)) into out;
 return out;
end $$;
create or replace function public.global_admin_set_app_enabled(p_enabled boolean)
returns boolean language plpgsql security definer set search_path = public, auth
as $$ begin if not public.is_global_admin() then raise exception 'غير مصرح: صلاحية المدير العام مطلوبة'; end if;
 update public.global_app_control set enabled=p_enabled,updated_at=now(),updated_by=auth.uid() where id=true; return p_enabled; end $$;
create or replace function public.global_admin_set_store_enabled(p_organization_id uuid,p_enabled boolean)
returns boolean language plpgsql security definer set search_path = public, auth
as $$ begin if not public.is_global_admin() then raise exception 'غير مصرح: صلاحية المدير العام مطلوبة'; end if;
 update public.organization_settings set enabled=p_enabled,updated_at=now() where organization_id=p_organization_id;
 if not found then raise exception 'لم يتم العثور على إعدادات المتجر'; end if; return p_enabled; end $$;
grant execute on function public.is_global_admin() to authenticated;
grant execute on function public.global_admin_state() to authenticated;
grant execute on function public.global_admin_set_app_enabled(boolean) to authenticated;
grant execute on function public.global_admin_set_store_enabled(uuid,boolean) to authenticated;