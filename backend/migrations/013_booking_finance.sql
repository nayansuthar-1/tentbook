alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking', 'booking_item',
    'dispatch', 'return', 'payment'));

create function record_payment_sync_change() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare next_version bigint;
begin
  insert into public.sync_streams (shop_id, version) values (NEW.shop_id, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
  values (NEW.shop_id, next_version, 'payment', NEW.id, jsonb_build_object(
    'id', NEW.id, 'bookingId', NEW.booking_id, 'kind', NEW.kind,
    'amountRupees', NEW.amount_rupees, 'mode', NEW.mode,
    'paidAt', NEW.paid_at, 'note', NEW.note,
    'createdAt', NEW.created_at, 'updatedAt', NEW.updated_at,
    'deletedAt', NEW.deleted_at));
  return NEW;
end $$;
create trigger payments_sync_change after insert or update on payments
  for each row execute function record_payment_sync_change();

-- Financial entries are append only through the application. Existing records
-- are backfilled for devices that have not seen them before.
update payments set updated_at = updated_at;
