-- Non-destructive verification for the Essam Inventory schema.
-- Run in the Supabase SQL Editor of the dedicated inventory project after migration 001.
with expected(table_name) as (
  values
    ('organizations'),
    ('organization_members'),
    ('products'),
    ('customers'),
    ('suppliers'),
    ('sales'),
    ('sale_items'),
    ('purchases'),
    ('purchase_items'),
    ('expenses')
)
select
  e.table_name,
  (c.table_name is not null) as exists_in_public,
  coalesce(c.relrowsecurity, false) as row_level_security_enabled
from expected e
left join pg_catalog.pg_class c
  on c.relname = e.table_name
left join pg_catalog.pg_namespace n
  on n.oid = c.relnamespace and n.nspname = 'public'
where c.oid is null or n.nspname = 'public'
order by e.table_name;
