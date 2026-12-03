-- TentBook initial schema for Supabase Postgres. All timestamps are UTC instants.
create extension if not exists pgcrypto;

create table admin_users (
  id uuid primary key default gen_random_uuid(),
  email text not null unique,
  password_hash text not null,
  role text not null check (role in ('super_admin', 'support_sales')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table shops (
  id uuid primary key default gen_random_uuid(),
  shop_name text not null,
  owner_name text not null,
  phone text not null,
  address text,
  town text,
  district text,
  gstin text,
  upi_id text,
  logo_path text,
  invoice_footer text,
  invoice_terms text,
  sales_referrer text,
  last_sync_at timestamptz,
  last_app_version text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table licenses (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  key_hash text not null unique,
  license_type text not null check (license_type in ('lifetime', 'subscription')),
  status text not null default 'active' check (status in ('active', 'revoked')),
  starts_at timestamptz not null,
  expires_at timestamptz,
  grace_days integer not null default 7 check (grace_days >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  check (expires_at is null or expires_at > starts_at)
);
create index licenses_shop_idx on licenses(shop_id, status);

create table devices (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  license_id uuid not null,
  device_id_hash text not null,
  device_label text,
  platform text not null check (platform in ('android', 'web', 'ios')),
  app_version text,
  bound_at timestamptz not null default now(),
  last_check_at timestamptz,
  last_sync_at timestamptz,
  unbound_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, license_id) references licenses(shop_id, id)
);
create unique index devices_active_binding_idx on devices(license_id, device_id_hash) where unbound_at is null and deleted_at is null;

create table staff (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  name text not null,
  phone text,
  role text not null check (role in ('owner', 'manager', 'staff')),
  pin_hash text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id)
);
create index staff_shop_idx on staff(shop_id, is_active);

create table master_items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null,
  unit text not null,
  default_rate_rupees bigint not null default 0 check (default_rate_rupees >= 0),
  default_pricing_mode text not null default 'per_event' check (default_pricing_mode in ('per_day', 'per_event')),
  image_path text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table items (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  master_item_id uuid references master_items(id),
  name text not null,
  unit text not null,
  stock_quantity integer not null default 0 check (stock_quantity >= 0),
  pricing_mode text not null check (pricing_mode in ('per_day', 'per_event')),
  rate_rupees bigint not null default 0 check (rate_rupees >= 0),
  loss_charge_rupees bigint not null default 0 check (loss_charge_rupees >= 0),
  image_path text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id)
);
create index items_shop_search_idx on items(shop_id, name) where deleted_at is null;

create table customers (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  name text not null,
  phone text,
  address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id)
);
create index customers_shop_phone_idx on customers(shop_id, phone);

create table bookings (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  customer_id uuid not null,
  venue text,
  event_type text not null check (event_type in ('wedding', 'mundan', 'feast', 'other')),
  event_start_date date not null,
  event_end_date date not null,
  delivery_at timestamptz,
  expected_return_at timestamptz,
  status text not null default 'draft' check (status in ('draft', 'confirmed', 'dispatched', 'returned', 'closed', 'cancelled')),
  cancellation_reason text,
  notes text,
  extra_charges_rupees bigint not null default 0 check (extra_charges_rupees >= 0),
  discount_rupees bigint not null default 0 check (discount_rupees >= 0),
  gst_enabled boolean not null default false,
  gst_basis_points integer not null default 0 check (gst_basis_points between 0 and 10000),
  due_date date,
  created_by_staff_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, customer_id) references customers(shop_id, id),
  foreign key (shop_id, created_by_staff_id) references staff(shop_id, id),
  check (event_end_date >= event_start_date)
);
create index bookings_availability_idx on bookings(shop_id, status, event_start_date, event_end_date) where deleted_at is null;
create index bookings_due_idx on bookings(shop_id, due_date) where deleted_at is null;

create table booking_items (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  item_id uuid,
  one_off_name text,
  one_off_image_path text,
  unit text not null,
  quantity integer not null check (quantity > 0),
  rate_rupees bigint not null check (rate_rupees >= 0),
  loss_charge_rupees bigint not null default 0 check (loss_charge_rupees >= 0),
  pricing_mode text not null check (pricing_mode in ('per_day', 'per_event')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  unique (shop_id, booking_id, id),
  foreign key (shop_id, booking_id) references bookings(shop_id, id),
  foreign key (shop_id, item_id) references items(shop_id, id),
  check (item_id is not null or nullif(trim(one_off_name), '') is not null)
);
create index booking_items_booking_idx on booking_items(shop_id, booking_id) where deleted_at is null;

create table dispatch_records (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  staff_id uuid not null,
  customer_representative text,
  proof_image_path text,
  dispatched_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  unique (shop_id, booking_id, id),
  foreign key (shop_id, booking_id) references bookings(shop_id, id),
  foreign key (shop_id, staff_id) references staff(shop_id, id)
);
create table dispatch_lines (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  dispatch_record_id uuid not null,
  booking_item_id uuid not null,
  quantity integer not null check (quantity > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, booking_id, dispatch_record_id) references dispatch_records(shop_id, booking_id, id),
  foreign key (shop_id, booking_id, booking_item_id) references booking_items(shop_id, booking_id, id)
);

create table return_records (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  staff_id uuid not null,
  returned_at timestamptz not null,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  unique (shop_id, booking_id, id),
  foreign key (shop_id, booking_id) references bookings(shop_id, id),
  foreign key (shop_id, staff_id) references staff(shop_id, id)
);
create table return_lines (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  return_record_id uuid not null,
  booking_item_id uuid not null,
  returned_quantity integer not null default 0 check (returned_quantity >= 0),
  damaged_quantity integer not null default 0 check (damaged_quantity >= 0),
  lost_quantity integer not null default 0 check (lost_quantity >= 0),
  charge_override_rupees bigint check (charge_override_rupees >= 0),
  charge_waived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, booking_id, return_record_id) references return_records(shop_id, booking_id, id),
  foreign key (shop_id, booking_id, booking_item_id) references booking_items(shop_id, booking_id, id),
  check (damaged_quantity <= returned_quantity)
);

create table payments (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  kind text not null check (kind in ('advance', 'deposit', 'partial', 'final', 'refund')),
  amount_rupees bigint not null check (amount_rupees <> 0),
  mode text not null check (mode in ('cash', 'upi', 'bank')),
  paid_at timestamptz not null,
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, booking_id) references bookings(shop_id, id),
  check ((kind = 'refund' and amount_rupees < 0) or (kind <> 'refund' and amount_rupees > 0))
);
create index payments_booking_idx on payments(shop_id, booking_id, paid_at) where deleted_at is null;

create table invoices (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null,
  booking_id uuid not null,
  invoice_number text not null,
  issued_at timestamptz not null,
  snapshot jsonb not null,
  grand_total_rupees bigint not null check (grand_total_rupees >= 0),
  paid_rupees bigint not null,
  due_rupees bigint not null,
  pdf_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  unique (shop_id, invoice_number),
  foreign key (shop_id, booking_id) references bookings(shop_id, id)
);

create table activity_logs (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  staff_id uuid,
  action text not null,
  target_type text not null,
  target_id uuid not null,
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id),
  foreign key (shop_id, staff_id) references staff(shop_id, id)
);
create index activity_logs_shop_time_idx on activity_logs(shop_id, occurred_at desc);

create table announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  starts_at timestamptz not null,
  ends_at timestamptz,
  created_by_admin_id uuid references admin_users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (ends_at is null or ends_at > starts_at)
);
create table announcement_targets (
  announcement_id uuid not null references announcements(id),
  shop_id uuid not null references shops(id),
  primary key (announcement_id, shop_id)
);

create table app_versions (
  id uuid primary key default gen_random_uuid(),
  platform text not null unique check (platform in ('android', 'web', 'ios')),
  minimum_version text not null,
  force_update_message text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table support_notes (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  admin_user_id uuid not null references admin_users(id),
  note text not null,
  ticket_status text not null default 'open' check (ticket_status in ('open', 'in_progress', 'resolved')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id)
);

create table admin_payments (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id),
  entry_type text not null check (entry_type in ('charge', 'receipt', 'refund')),
  amount_rupees bigint not null check (amount_rupees > 0),
  mode text check (mode in ('cash', 'upi', 'bank')),
  reference text,
  note text,
  occurred_at timestamptz not null,
  recorded_by_admin_id uuid not null references admin_users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (shop_id, id)
);
create index admin_payments_shop_time_idx on admin_payments(shop_id, occurred_at desc);

create table admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references admin_users(id),
  shop_id uuid references shops(id),
  action text not null,
  target_type text not null,
  target_id uuid,
  details jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index admin_audit_logs_time_idx on admin_audit_logs(occurred_at desc);

-- Supabase's public schema is API-exposed by default. No client role receives
-- policies; migration 002 grants the server's unprivileged tenant role access.
do $$
declare table_name text;
begin
  foreach table_name in array array[
    'admin_users','shops','licenses','devices','staff','master_items','items',
    'customers','bookings','booking_items','dispatch_records','dispatch_lines',
    'return_records','return_lines','payments','invoices','activity_logs',
    'announcements','announcement_targets','app_versions','support_notes',
    'admin_payments','admin_audit_logs'
  ] loop
    execute format('alter table %I enable row level security', table_name);
  end loop;
end $$;
