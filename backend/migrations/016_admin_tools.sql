-- Phase 17 reads these global records by status, target and time.
create index if not exists master_items_active_order_idx
  on master_items (sort_order, name, id) where deleted_at is null;
create index if not exists announcements_active_window_idx
  on announcements (starts_at desc, id desc) where deleted_at is null;
create index if not exists announcement_targets_shop_idx
  on announcement_targets (shop_id, announcement_id);
create index if not exists admin_audit_logs_shop_time_idx
  on admin_audit_logs (shop_id, occurred_at desc, id desc) where deleted_at is null;
