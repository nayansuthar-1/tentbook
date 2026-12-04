-- Per-shop versions serialize commits, so a pull cursor cannot skip a late commit.
grant update (logo_path) on shops to tentbook_api;
create table sync_streams (
  shop_id uuid primary key references shops(id),
  version bigint not null default 0
);
create table sync_changes (
  shop_id uuid not null references shops(id),
  version bigint not null,
  entity_type text not null check (entity_type in ('shop', 'customer')),
  entity_id uuid not null,
  payload jsonb not null,
  changed_at timestamptz not null default now(),
  primary key (shop_id, version)
);
create index sync_changes_entity_idx on sync_changes
  (shop_id, entity_type, entity_id, version desc);
alter table sync_streams enable row level security;
alter table sync_changes enable row level security;
grant select on sync_changes to tentbook_api;
create policy sync_changes_tenant_select on sync_changes for select to tentbook_api
  using (shop_id = nullif(current_setting('tentbook.shop_id', true), '')::uuid);

create function record_sync_change() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare
  tenant uuid;
  next_version bigint;
  record_type text;
  body jsonb;
begin
  if TG_TABLE_NAME = 'shops' then
    tenant := NEW.id;
    record_type := 'shop';
    body := jsonb_build_object(
      'id', NEW.id, 'shopName', NEW.shop_name, 'ownerName', NEW.owner_name,
      'phone', NEW.phone, 'address', NEW.address, 'gstin', NEW.gstin,
      'upiId', NEW.upi_id, 'logoPath', NEW.logo_path,
      'invoiceFooter', NEW.invoice_footer, 'invoiceTerms', NEW.invoice_terms,
      'createdAt', NEW.created_at, 'updatedAt', NEW.updated_at,
      'deletedAt', NEW.deleted_at);
  else
    tenant := NEW.shop_id;
    record_type := 'customer';
    body := jsonb_build_object(
      'id', NEW.id, 'name', NEW.name, 'phone', NEW.phone,
      'address', NEW.address, 'createdAt', NEW.created_at,
      'updatedAt', NEW.updated_at, 'deletedAt', NEW.deleted_at);
  end if;
  insert into public.sync_streams (shop_id, version) values (tenant, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
    values (tenant, next_version, record_type, NEW.id, body);
  return NEW;
end $$;

create trigger shops_sync_change after insert or update on shops
  for each row execute function record_sync_change();
create trigger customers_sync_change after insert or update on customers
  for each row execute function record_sync_change();

-- Existing shops become visible to newly activated devices at cursor zero.
update shops set updated_at = updated_at where deleted_at is null;
update customers set updated_at = updated_at;
