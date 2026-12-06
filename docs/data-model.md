# Data model

The authoritative relational schema is `backend/migrations/001_initial.sql`. `shop_id` identifies a tenant. IDs are UUIDs, generated on device for offline-created records and retained during sync. Mutable rows carry timestamps and nullable soft-delete markers. Records with money are never hard-deleted.

## Identity and licensing

| Table | Main fields |
| --- | --- |
| `admin_users` | Email, password hash, role, active flag. Global. |
| `shops` | Shop and owner details, GSTIN, UPI, invoice terms, logo, last sync metadata. |
| `licenses` | Shop, key hash, lifetime/subscription type, start, optional expiry, grace days, status. |
| `devices` | Shop, license, hashed device ID, binding and check times, app version. |
| `staff` | Shop, name, phone, role, PIN hash, active flag. |

Only hashes of license keys and device identifiers are stored on the server. License validity depends on status, start, optional expiry and device binding. One current license per shop and one bound device per license are enforced by indexes; revoked licenses and unbound devices stay in history. Regenerating a key unbinds devices. There is no fixed price or plan table.

## Operational records

| Table | Main fields and relationships |
| --- | --- |
| `master_items` | Global default catalog name, unit, image path and default rental pricing. |
| `items` | Shop catalog, optional master item, stock, pricing mode, rate, loss charge, image path. |
| `customers` | Shop customer name, phone and address. |
| `bookings` | Customer, venue, event/delivery/return dates, status, cancellation, charges, tax, due date. |
| `booking_items` | Booking, optional catalog item, one-off item details, quantity, rate snapshot, pricing mode. |
| `dispatch_records` and `dispatch_lines` | Booking, staff, recipient, proof, time and quantities. |
| `return_records` and `return_lines` | Booking, staff, time, per-item returned/damaged/lost quantities and charges. Multiple records allow partial returns. |
| `payments` | Booking, kind, signed amount, mode, date and note. Refunds are negative. |
| `invoices` | Booking, unique number, financial snapshot, PDF path and issue time. |
| `activity_logs` | Actor, action, target, timestamp and change metadata. |

## Seller operations

| Table | Main fields |
| --- | --- |
| `announcements` | Message, publish window and optional shop targets. |
| `app_versions` | Platform, minimum version and force-update message. |
| `support_notes` | Shop, admin author, note and ticket status. |
| `admin_payments` | Shop, manually entered charge/receipt/refund, mode, reference, date and note. No fixed pricing. |
| `admin_audit_logs` | Admin actor, action, target, timestamp and change metadata. |

The seller balance is the sum of charges minus receipts plus refunds. Refunds cannot exceed receipts net of earlier refunds. Financial entries are append only and list pages contain 25 entries, while totals include the full history.

## Offline sync and recovery

`sync_streams` keeps a transactionally serialized version counter for each shop. Triggers append shop-profile, customer, item, booking and booking-item changes to `sync_changes`, including soft-delete tombstones. Atomic dispatch and return transactions append aggregate records with their counted lines. Tenant RLS limits reads of that stream. Drift schema version 7 stores a saved cursor and last-seen server versions for shop, customer, item, booking, booking-item, dispatch and return records. The `sync_outbox` stores unsent edits, attempts and conflicts. A same-shop logical JSON backup includes tenant rows, cursor and outbox but excludes the license key and device ID. Restore accepts schema versions 2–7.

## Calculations reserved for service layer

- Availability: stock minus quantities of overlapping Confirmed and Dispatched bookings. Overlap uses inclusive event dates.
- Item amount: quantity × integer rate × inclusive day count, or quantity × rate for per-event pricing.
- Missing quantity: cumulative dispatched minus cumulative returned minus cumulative lost. Damaged quantity is part of returned quantity and tracked separately. A booking becomes Returned when every dispatched item is accounted for; each partial return remains an immutable record.
- Loss charge: (lost + damaged) × item's loss rate, adjusted by an explicit override or waiver.
- Due: grand total minus signed payment sum. A refundable deposit counts as received until its refund is recorded.
- Overdue: due greater than zero and current date after due date.

Rate snapshots on booking lines protect old bills when catalog rates change. These formulas receive unit tests as their service layer is implemented.
