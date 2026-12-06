-- Staff credentials and booking assignments are scoped to the active shop.
alter table staff add column credential_version integer not null default 1;
alter table staff add constraint staff_credential_version_positive check (credential_version > 0);
create unique index staff_shop_phone_active_idx on staff(shop_id, phone)
  where phone is not null and deleted_at is null;

create table booking_assignments (
  shop_id uuid not null,
  booking_id uuid not null,
  staff_id uuid not null,
  assigned_at timestamptz not null default now(),
  assigned_by_staff_id uuid,
  primary key (shop_id, booking_id, staff_id),
  foreign key (shop_id, booking_id) references bookings(shop_id, id),
  foreign key (shop_id, staff_id) references staff(shop_id, id),
  foreign key (shop_id, assigned_by_staff_id) references staff(shop_id, id)
);
create index booking_assignments_staff_idx on booking_assignments(shop_id, staff_id);
alter table booking_assignments enable row level security;
grant select, insert, delete on booking_assignments to tentbook_api;
create policy booking_assignments_tenant on booking_assignments for all to tentbook_api
  using (shop_id = nullif(current_setting('tentbook.shop_id', true), '')::uuid)
  with check (shop_id = nullif(current_setting('tentbook.shop_id', true), '')::uuid);

create index activity_logs_staff_time_idx on activity_logs(shop_id, staff_id, occurred_at desc);

create function record_staff_activity() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare actor uuid;
begin
  actor := nullif(current_setting('tentbook.staff_id', true), '')::uuid;
  insert into public.activity_logs (shop_id, staff_id, action, target_type, target_id)
  values (NEW.shop_id, actor, TG_TABLE_NAME || '.' || lower(TG_OP),
    TG_TABLE_NAME, NEW.id);
  return NEW;
end $$;

create trigger bookings_staff_activity after insert or update on bookings
  for each row execute function record_staff_activity();
create trigger customers_staff_activity after insert or update on customers
  for each row execute function record_staff_activity();
create trigger items_staff_activity after insert or update on items
  for each row execute function record_staff_activity();
create trigger booking_items_staff_activity after insert or update on booking_items
  for each row execute function record_staff_activity();
create trigger dispatch_staff_activity after insert on dispatch_records
  for each row execute function record_staff_activity();
create trigger returns_staff_activity after insert on return_records
  for each row execute function record_staff_activity();
create trigger payments_staff_activity after insert on payments
  for each row execute function record_staff_activity();
create trigger invoices_staff_activity after insert on invoices
  for each row execute function record_staff_activity();
