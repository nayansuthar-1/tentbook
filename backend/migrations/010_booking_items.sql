alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking', 'booking_item'));

create unique index booking_items_one_catalog_item_idx
  on booking_items(shop_id, booking_id, item_id)
  where item_id is not null and deleted_at is null;

create function record_booking_item_sync_change() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare next_version bigint;
begin
  insert into public.sync_streams (shop_id, version) values (NEW.shop_id, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
  values (NEW.shop_id, next_version, 'booking_item', NEW.id, jsonb_build_object(
    'id', NEW.id, 'bookingId', NEW.booking_id, 'itemId', NEW.item_id,
    'oneOffName', NEW.one_off_name, 'oneOffImagePath', NEW.one_off_image_path,
    'unit', NEW.unit, 'quantity', NEW.quantity,
    'rateRupees', NEW.rate_rupees, 'lossChargeRupees', NEW.loss_charge_rupees,
    'pricingMode', NEW.pricing_mode, 'createdAt', NEW.created_at,
    'updatedAt', NEW.updated_at, 'deletedAt', NEW.deleted_at));
  return NEW;
end $$;

create trigger booking_items_sync_change after insert or update on booking_items
  for each row execute function record_booking_item_sync_change();

-- Existing booking lines become visible to a new device at cursor zero.
update booking_items set updated_at = updated_at;
