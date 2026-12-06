# Architecture

```text
TentBook/
  app/                 Flutter Android + responsive web app
    lib/core/          Design system, strings, routing, local Drift database
    lib/features/      Business modules added phase by phase
  admin/               Separate responsive Flutter Web seller console
    lib/core/          Shared design language and adaptive layout
    lib/features/      Seller modules added phase by phase
  backend/             Node.js/Express API
    migrations/        Versioned PostgreSQL schema for Supabase
    src/               API and domain code added phase by phase
  docs/                Architecture, schema and setup instructions
```

The Android and web business app use a local database as their source of truth. Drift uses SQLite on Android and SQLite WASM in the browser, with OPFS where supported and an IndexedDB fallback. A durable outbox uploads changes to the Node API when connected. Supabase Postgres holds the cross-device copy. Compact shop logos up to 512 KB currently use the shop's database row; future item and booking photos are planned for object storage. The API owns authentication, authorization and access to Supabase. Browser clients never receive a database service-role key.

Drift web setup and storage behavior follow the [official Drift web guide](https://drift.simonbinder.eu/platforms/web/). The bundled WASM and worker come from the matching [Drift 2.35.4 release](https://github.com/simolus3/drift/releases/tag/drift-2.35.4).

All tenant-owned rows carry `shop_id`. Foreign keys include the tenant key where possible, so a booking cannot reference another shop's item or customer. The API uses its owner connection for seller administration. Each tenant transaction switches to the unprivileged `tentbook_api` role with a transaction-local `tentbook.shop_id` setting; RLS policies permit only rows for that shop. App profile requests derive the shop ID from the verified license key and bound device ID before entering a tenant transaction. Direct client database access is outside this design.

Every synced row has a UUID primary key, `created_at`, `updated_at` and nullable `deleted_at`. Phase 7 introduced a per-shop, commit-ordered change stream, now extended to shop profiles, customers, items, bookings, booking lines and dispatch aggregates. The app stores its pull cursor and pending writes locally. Customer, item, booking and booking-line pushes use the last seen server version; a stale edit stays local as a visible conflict until the user chooses the server copy or retries their own. A dispatch is an immutable record with counted lines; it pushes after its booking and lines, and the server changes the booking to `dispatched` in the same transaction. A conflicting dispatch remains local until its server copy is chosen. Soft deletes travel as tombstones. Profile drafts saved while offline take precedence when they reconnect; the profile API then emits a change for other devices.

The seller console manages licenses and the master catalog. The app stores a verified license snapshot in secure storage for offline use, checks it on launch, resume and at intervals, and limits offline writes to the seller's grace period. A failed, expired or revoked license preserves locally cached profile data for reading and copying. Profile text and logo drafts use the local outbox and sync after a successful check. The app can export and restore a same-shop logical JSON backup of tenant data and pending changes. License credentials stay out of backup files; reactivation and, after reinstall, seller device unbinding are required before restore. The two Flutter applications share design rules, while keeping their code and release targets independent.

Money is stored as **integer INR rupees**. Rates and charges cannot contain fractional rupees. PostgreSQL uses `bigint`; Dart uses `int`. Dates are UTC instants in the database. Event date ranges are inclusive calendar dates; delivery and return timestamps are separate.

## UI direction

The interface uses high contrast, generous spacing, clearly labelled actions, large touch targets and simple progressive forms. On phones, primary tasks use bottom navigation and single-column forms. On wider web screens, navigation moves to a rail and content uses constrained multi-column layouts. The admin console uses the same visual language with denser tables where appropriate. Feature screens and actual usability validation are delivered in their respective phases.

## Phase boundaries

Phase 1 defined structure and database schemas. Phase 2 established the responsive visual system and English/Hindi support. Phase 3 added server authentication, shop identity, tenant RLS, catalog seeds and audit basics. Phase 4 added shop-customer administration, internal notes and responsive admin sign-in. Phase 5 added license and device lifecycle, activation checks and manual seller payments. Phase 6 added app activation, offline grace handling and the shop profile. Phase 7 added sync, conflict review and local backup/restore. Phase 8 added the item catalog. Phase 9 added customer quick-pick, booking forms, status rules and the calendar. Phase 10 added booking items, snapshot pricing, local date-range availability warnings and line sync. Phase 11 added the offline dispatch checklist and aggregate sync. Phase 12 added partial return history, loss charges and return aggregate sync. The remaining sequence is in [the development plan](development-plan.md).
