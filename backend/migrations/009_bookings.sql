alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking'));

create function record_booking_sync_change() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare next_version bigint;
begin
  insert into public.sync_streams (shop_id, version) values (NEW.shop_id, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
  values (NEW.shop_id, next_version, 'booking', NEW.id, jsonb_build_object(
    'id', NEW.id, 'customerId', NEW.customer_id, 'venue', NEW.venue,
    'eventType', NEW.event_type, 'eventStartDate', NEW.event_start_date,
    'eventEndDate', NEW.event_end_date, 'deliveryAt', NEW.delivery_at,
    'expectedReturnAt', NEW.expected_return_at, 'status', NEW.status,
    'cancellationReason', NEW.cancellation_reason, 'notes', NEW.notes,
    'extraChargesRupees', NEW.extra_charges_rupees,
    'discountRupees', NEW.discount_rupees, 'gstEnabled', NEW.gst_enabled,
    'gstBasisPoints', NEW.gst_basis_points, 'dueDate', NEW.due_date,
    'createdByStaffId', NEW.created_by_staff_id,
    'createdAt', NEW.created_at, 'updatedAt', NEW.updated_at,
    'deletedAt', NEW.deleted_at));
  return NEW;
end $$;

create trigger bookings_sync_change after insert or update on bookings
  for each row execute function record_booking_sync_change();

-- Bookings created before this migration must be visible to a new device.
update bookings set updated_at = updated_at;
