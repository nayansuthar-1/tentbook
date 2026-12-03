# Phase 1 architecture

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

The Android and web business app use a local database as their source of truth. Drift uses SQLite on Android and SQLite WASM in the browser, with OPFS where supported and an IndexedDB fallback. The web app must be tested for offline reload and storage persistence in supported browsers. A durable outbox uploads changes to the Node API when connected. Supabase Postgres holds the cross-device copy; Supabase Storage holds synced images. The API owns authentication, authorization and access to Supabase. Browser clients never receive a database service-role key.

Drift web setup and storage behavior follow the [official Drift web guide](https://drift.simonbinder.eu/platforms/web/). The bundled WASM and worker come from the matching [Drift 2.35.4 release](https://github.com/simolus3/drift/releases/tag/drift-2.35.4).

All tenant-owned rows carry `shop_id`. Foreign keys include the tenant key where possible, so a booking cannot reference another shop's item or customer. API queries must derive the shop from verified credentials. PostgreSQL row-level security can provide defense in depth once the API's per-request tenant context is implemented; direct client database access is outside this design.

Every synced row has a UUID primary key, `created_at`, `updated_at` and nullable `deleted_at`. These support offline-created IDs, last-write-wins sync and tombstones. The exact sync protocol, conflict handling and background schedule are Phase 8 work.

The seller console manages licenses and the master catalog. The app stores a verified license snapshot for offline use. Binding, grace periods and validity checks are planned across Phases 3–6 in the revised roadmap. The two Flutter applications share design rules, while keeping their code and release targets independent.

Money is stored as **integer INR rupees**. Rates and charges cannot contain fractional rupees. PostgreSQL uses `bigint`; Dart uses `int`. Dates are UTC instants in the database. Event date ranges are inclusive calendar dates; delivery and return timestamps are separate.

## UI direction

The interface uses high contrast, generous spacing, clearly labelled actions, large touch targets and simple progressive forms. On phones, primary tasks use bottom navigation and single-column forms. On wider web screens, navigation moves to a rail and content uses constrained multi-column layouts. The admin console uses the same visual language with denser tables where appropriate. Feature screens and actual usability validation are delivered in their respective phases.

## Phase boundaries

Phase 1 defined structure, database schemas and provisional shells. The revised small-phase sequence is in [the development plan](development-plan.md). Phase 2 establishes the PDF-inspired responsive visual system and English/Hindi support before feature screens.
