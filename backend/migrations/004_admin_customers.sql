create index shops_active_created_idx on shops (created_at desc, id desc)
  where deleted_at is null;
create index shops_active_district_idx on shops (lower(district))
  where deleted_at is null;
create index support_notes_shop_created_idx on support_notes (shop_id, created_at desc)
  where deleted_at is null;
