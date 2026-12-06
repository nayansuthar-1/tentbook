alter table return_records alter column staff_id drop not null;
alter table return_records add column staff_name text not null default '';
update return_records r set staff_name = coalesce(
  (select s.name from staff s where s.shop_id=r.shop_id and s.id=r.staff_id),
  'Owner');
alter table return_records add constraint return_staff_name_check
  check (length(trim(staff_name)) between 1 and 160);

create unique index return_one_active_line_idx
  on return_lines(shop_id, return_record_id, booking_item_id)
  where deleted_at is null;
alter table return_lines add constraint return_line_nonempty_check
  check (returned_quantity + lost_quantity > 0);
alter table return_lines add constraint return_line_waiver_check
  check (not charge_waived or charge_override_rupees is null);

alter table sync_changes drop constraint sync_changes_entity_type_check;
alter table sync_changes add constraint sync_changes_entity_type_check
  check (entity_type in ('shop', 'customer', 'item', 'booking', 'booking_item', 'dispatch', 'return'));

create function record_return_sync_change(p_shop_id uuid, p_id uuid) returns bigint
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
  select r.shop_id, next_version, 'return', r.id, jsonb_build_object(
    'id', r.id, 'bookingId', r.booking_id, 'staffName', r.staff_name,
    'staffId', r.staff_id, 'returnedAt', r.returned_at, 'notes', r.notes,
    'createdAt', r.created_at, 'updatedAt', r.updated_at,
    'deletedAt', r.deleted_at, 'lines',
    coalesce((select jsonb_agg(jsonb_build_object(
      'id', l.id, 'bookingItemId', l.booking_item_id,
      'returnedQuantity', l.returned_quantity,
      'damagedQuantity', l.damaged_quantity,
      'lostQuantity', l.lost_quantity,
      'chargeOverrideRupees', l.charge_override_rupees,
      'chargeWaived', l.charge_waived,
      'createdAt', l.created_at, 'updatedAt', l.updated_at,
      'deletedAt', l.deleted_at) order by l.id)
      from public.return_lines l where l.shop_id=r.shop_id
        and l.return_record_id=r.id and l.deleted_at is null), '[]'::jsonb))
  from public.return_records r where r.shop_id=p_shop_id and r.id=p_id;
  return next_version;
end $$;
revoke all on function record_return_sync_change(uuid, uuid) from public;
grant execute on function record_return_sync_change(uuid, uuid) to tentbook_api;

-- Existing returns are rare before this phase, but backfill their aggregate
-- so a new device sees any rows already entered by another integration.
do $$ declare r record; begin
  for r in select shop_id, id from return_records where deleted_at is null loop
    perform set_config('tentbook.shop_id', r.shop_id::text, true);
    perform record_return_sync_change(r.shop_id, r.id);
  end loop;
end $$;
