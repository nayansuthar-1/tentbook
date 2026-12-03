-- Run with the database owner. API tenant queries switch to this NOLOGIN role.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'tentbook_api') then
    create role tentbook_api nologin;
  elsif exists (
    select 1 from pg_roles where rolname = 'tentbook_api'
      and (rolcanlogin or rolsuper or rolbypassrls)
  ) then
    raise exception 'tentbook_api must be a NOLOGIN role without superuser or BYPASSRLS';
  end if;
end $$;
grant tentbook_api to current_user;
grant usage on schema public to tentbook_api;

create table admin_refresh_sessions (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references admin_users(id),
  token_hash text not null unique,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
alter table admin_refresh_sessions enable row level security;
create index admin_refresh_sessions_user_idx on admin_refresh_sessions(admin_user_id);

-- The owner connection is used only for seller administration. Tenant work
-- switches to tentbook_api inside a transaction and sets tentbook.shop_id.
grant select on shops, master_items to tentbook_api;
grant select, insert, update on
  licenses, devices, staff, items, customers, bookings, booking_items,
  dispatch_records, dispatch_lines, return_records, return_lines, payments,
  invoices to tentbook_api;
grant select, insert on activity_logs to tentbook_api;

create policy shops_tenant_select on shops for select to tentbook_api
  using (id = nullif(current_setting('tentbook.shop_id', true), '')::uuid and deleted_at is null);
create policy master_items_tenant_select on master_items for select to tentbook_api
  using (deleted_at is null);

do $$
declare table_name text;
begin
  foreach table_name in array array[
    'licenses','devices','staff','items','customers','bookings','booking_items',
    'dispatch_records','dispatch_lines','return_records','return_lines',
    'payments','invoices','activity_logs'
  ] loop
    execute format(
      'create policy %I on %I for all to tentbook_api '
      || 'using (shop_id = nullif(current_setting(''tentbook.shop_id'', true), '''')::uuid) '
      || 'with check (shop_id = nullif(current_setting(''tentbook.shop_id'', true), '''')::uuid)',
      table_name || '_tenant', table_name
    );
  end loop;
end $$;
