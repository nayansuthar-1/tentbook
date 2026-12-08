
# TentBook development plan

This plan records the latest user direction. It takes precedence over conflicting details in the original `TENTBOOK.md` brief.

## Current product decisions

- Business app: one Flutter codebase for Android and fully responsive web now. iOS is a later target.
- Seller admin console: a separate responsive Flutter Web application.
- Server: Node.js/Express. Database: PostgreSQL on Supabase. The business app stores data locally with Drift and syncs through the server.
- Business app language: **English and Hindi** on both Android and web. Use one localization system and let users switch languages. Keep content readable offline.
- Currency: integer INR rupees with Indian digit grouping.
- Booking payments are recorded manually by the tent house in the business app; the app does not process payments. Seller payments for licenses are recorded manually in the separate admin console.
- Source control: `https://github.com/nayansuthar-1/tentbook.git`, branch `main`. Push completed, verified phases there.
- UI reference: [Tent House Manager - App UI.pdf](../Tent%20House%20Manager%20-%20App%20UI.pdf). It is a **reference**, not a frozen specification. The user can change the design during development; record changes and apply them to the active or next relevant phase.

## Design reference

The PDF is one page showing 12 phone screens: activation, home, booking calendar, new booking, add items, dispatch, return, payment, invoice, dues, reports and staff. It uses warm neutral backgrounds, orange primary buttons, white cards, clear status colors, prominent rupee amounts and a five-destination bottom bar (Home, Bookings, Items, Money, More).

The current app visual pass measures the reference at a 390 px phone width. Use `#FAF7F2` for the canvas, `#D9480F` for primary orange, `#1F2937` for main text, `#6B7280` for secondary text, and `#E8E2D9` for borders. Screen headings are 22 px; the activation heading is 26 px; section headings are 16 px; form and card text is mostly 12–15 px; prominent metrics are 26–28 px. The PDF embeds glyph outlines without a recoverable original font name. Bundled Inter closely matches its Latin glyph widths, and bundled Noto Sans Devanagari supports Hindi offline. The Inter assets are licensed under SIL OFL in `app/assets/fonts/INTER-OFL.txt`.

Use these as the visual starting point for the business app. On wide web screens, adapt navigation and content into responsive rails, grids and bounded reading widths while keeping the same hierarchy and actions. The admin console has no dedicated reference screens; it now bundles the same Inter font and shares the warm palette, compact card geometry and control styling. The business app's bottom navigation uses recognizable icons and labels. Do not treat sample names, figures or dates in the PDF as real data. Validate readable type, large touch targets, keyboard access and Hindi text fit at phone and desktop widths.

## How each phase is handled

Complete **one small phase at a time**. At the end of each phase: run relevant checks, push the finished code to `main`, report files changed, run commands and manual checks, then pause for review before beginning the next phase. Design feedback can revise the next phase or the current phase before it is accepted. Keep `MEMORY.md` current so decisions and findings do not need rediscovery.

| Phase | Scope | Reviewable result |
| --- | --- | --- |
| **1 — Foundation (done)** | Monorepo, Flutter Android/web and admin web scaffolds, local Drift schema, PostgreSQL schema and docs. | Projects build; schema checks pass. The current shells are provisional and will be restyled in Phase 2. |
| **2 — Visual system and English/Hindi (done)** | Extract reusable colors, type, spacing, cards and navigation from the PDF. Add Flutter localization files, language switching and persistence. Restyle activation/home shells and establish responsive web layouts. | Phone and desktop previews in both languages; responsive layout and Hindi text verified. |
| **3 — Server identity and tenant foundation (done)** | Supabase Postgres connection, migrations, admin login/refresh, shop identity, tenant isolation, validation, audit basics and catalog seed. | API integration tests with two shops; secrets remain server-side. |
| **4 — Admin customers (done)** | Responsive admin login and customer list, search/filter, add/edit profile and seller notes. | Admin can manage shops on narrow and wide screens. |
| **5 — Admin licenses and seller payments (done)** | Issue/renew/revoke/regenerate licenses, device unbind, manual charges/receipts/refunds and balance. No fixed pricing. | Activation and payment records work; license edge cases are tested. |
| **6 — App activation and shop profile (done)** | License key + phone activation, device binding, offline grace, readable data on expiry, business profile and settings. | Activate on Android and web, reopen offline, handle expired/revoked state safely. |
| **7 — Offline sync and recovery foundation (done)** | Durable outbox, push/pull, timestamps, soft deletes, conflict rules, backup and restore; browser storage persistence checks. | Create and edit offline, reconnect, sync across devices, restore after reinstall. |
| **8 — Item catalog (done)** | Seeded common items with bundled images, stock/rates/loss charges, custom item photos, edit/deactivate, search/filter. | Manage 500+ items smoothly on Android and web. |
| **9 — Customers and booking calendar (done)** | Customer quick-pick, month/day views, booking create/edit/cancel/reschedule/soft delete and status rules. | Calendar and forms match the reference flow in both languages. |
| **10 — Booking items and availability (done)** | Image grid, one-off items, quantity/rate snapshots, date-range availability and shortage warnings. | Double-booking cases are covered by tests; manual review steps are in `docs/setup.md`. |
| **11 — Dispatch (done)** | Counts, staff, recipient, timestamp and optional loading photo; permission-aware flow. | Completed a dispatch offline on the Android device, then synced and verified it in Supabase. Staff identity and role permissions remain in Phase 15; this phase records the shop owner as the actor. |
| **12 — Returns and loss (done)** | Partial return log, returned/damaged/lost counts, automatic charge, override and waiver. | Multiple returns reconcile to the original dispatch without losing history. |
| **13 — Booking finance and dues (done)** | Extras, discount, optional GST, advance/deposit/partial/final payments, due date and dues filters. | Integer-rupee calculations and overdue rules are tested. |
| **14 — Invoices and sharing (done)** | Invoice numbering, A4 and practical receipt layout, PDF/print, WhatsApp share and due reminders. | Invoice snapshot and PDF checks pass; Android and web builds pass. Manual share and notification checks remain for device QA. |
| **15 — Staff and activity (done)** | Owner/manager/staff roles, PIN login, assigned bookings, permissions and activity log. | Tenant and role checks, assigned dispatch/return, token invalidation and offline action replay pass automated tests. Manual multi-device and physical-device checks remain in `docs/setup.md`. |
| **16 — Reports and dashboard (done)** | Item movement, loss, bookings, finance, top customers/items, CSV/PDF export and real home cards. | Report totals reconcile with source records. |
| **17 — Remaining admin tools (done)** | Support notes/status and device telemetry, master catalog management, app minimum version, announcements, seller dashboard and admin audit review. | Responsive seller workflows, tenant-targeted app feed and version gate pass local integration/widget tests. |
| **18 — Release readiness (local candidate ready; live rollout pending)** | Accessibility and Hindi review, low-end Android performance, web offline QA, security and regression checks, release docs and Android build. | QA-signed installable Android APK and both web release builds pass local checks. [Release guide](release.md) covers signing, hosting and final device/browser QA. A hosted HTTPS API, permanent signing key and live device checks are still needed before distribution. |
| **Later — iOS (project prepared; Mac validation pending)** | Add iOS project files, platform integrations, testing and release process when requested. | iOS Runner, platform identity, notifications, localized permissions, icons and release guide are prepared. A manually triggered macOS simulator workflow is ready; its build and physical-device QA remain pending. |

The seller console is currently planned in English. The bilingual requirement applies to the business app on both Android and web; this can be expanded to the seller console if requested.
