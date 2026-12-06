alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking', 'booking_item',
    'dispatch', 'return', 'payment', 'invoice'));

create function record_invoice_sync_change() returns trigger
language plpgsql security definer set search_path = pg_catalog, public as $$
declare next_version bigint;
begin
  insert into public.sync_streams (shop_id, version) values (NEW.shop_id, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
  values (NEW.shop_id, next_version, 'invoice', NEW.id, jsonb_build_object(
    'id', NEW.id, 'bookingId', NEW.booking_id,
    'invoiceNumber', NEW.invoice_number, 'issuedAt', NEW.issued_at,
    'snapshot', NEW.snapshot, 'grandTotalRupees', NEW.grand_total_rupees,
    'paidRupees', NEW.paid_rupees, 'dueRupees', NEW.due_rupees,
    'createdAt', NEW.created_at, 'updatedAt', NEW.updated_at,
    'deletedAt', NEW.deleted_at));
  return NEW;
end $$;
create trigger invoices_sync_change after insert or update on invoices
  for each row execute function record_invoice_sync_change();

update invoices set updated_at = updated_at;
