-- One current license per shop. Revoked licenses remain as history.
create unique index licenses_one_active_per_shop_idx on licenses (shop_id)
  where status = 'active' and deleted_at is null;

create index devices_license_active_idx on devices (license_id, bound_at desc)
  where unbound_at is null and deleted_at is null;

create unique index devices_one_bound_per_license_idx on devices (license_id)
  where unbound_at is null and deleted_at is null;

create index admin_payments_shop_active_idx on admin_payments (shop_id, occurred_at desc, id desc)
  where deleted_at is null;
