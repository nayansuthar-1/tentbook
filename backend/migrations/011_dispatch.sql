alter table dispatch_records alter column staff_id drop not null;
alter table dispatch_records add column staff_name text not null default '';
alter table dispatch_records add constraint dispatch_staff_name_check
  check (length(trim(staff_name)) between 1 and 160);
create unique index dispatch_one_active_per_booking_idx
  on dispatch_records(shop_id, booking_id) where deleted_at is null;
create unique index dispatch_one_active_line_idx
  on dispatch_lines(shop_id, dispatch_record_id, booking_item_id)
  where deleted_at is null;
alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking', 'booking_item', 'dispatch'));

-- A dispatch is appended after its counted lines are inserted. The booking
-- status trigger writes its own change immediately before this aggregate.
create function record_dispatch_sync_change(p_shop_id uuid, p_id uuid) returns bigint
language plpgsql security definer set search_path = pg_catalog, public as $$
declare next_version bigint;
begin
  if p_shop_id <> nullif(current_setting('tentbook.shop_id', true), '')::uuid then
    raise exception 'shop mismatch';
  end if;
  insert into public.sync_streams (shop_id, version) values (p_shop_id, 1)
    on conflict (shop_id) do update set version = public.sync_streams.version + 1
    returning version into next_version;
  insert into public.sync_changes (shop_id, version, entity_type, entity_id, payload)
  select d.shop_id, next_version, 'dispatch', d.id, jsonb_build_object(
    'id', d.id, 'bookingId', d.booking_id, 'staffName', d.staff_name,
    'staffId', d.staff_id, 'customerRepresentative', d.customer_representative,
    'proofImagePath', d.proof_image_path, 'dispatchedAt', d.dispatched_at,
    'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'deletedAt', d.deleted_at, 'lines',
    coalesce((select jsonb_agg(jsonb_build_object(
      'id', l.id, 'bookingItemId', l.booking_item_id, 'quantity', l.quantity,
      'createdAt', l.created_at, 'updatedAt', l.updated_at,
      'deletedAt', l.deleted_at) order by l.id)
      from public.dispatch_lines l where l.shop_id=d.shop_id
        and l.dispatch_record_id=d.id and l.deleted_at is null), '[]'::jsonb))
  from public.dispatch_records d where d.shop_id=p_shop_id and d.id=p_id;
  return next_version;
end $$;
revoke all on function record_dispatch_sync_change(uuid, uuid) from public;
grant execute on function record_dispatch_sync_change(uuid, uuid) to tentbook_api;
