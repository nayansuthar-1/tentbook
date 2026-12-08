# Local setup

For release signing, HTTPS hosting, build commands and the final device/browser QA matrix, see [Release readiness](release.md).
For the iOS project, Mac build steps and iPhone/iPad review, see [iOS build and device review](ios.md).

Requirements: Node.js 20+, npm, Flutter SDK with Android and web tooling. The API needs a development PostgreSQL database (Supabase Postgres in deployment).

```powershell
npm.cmd install
npm.cmd run check
Set-Location app
flutter.bat pub get
dart.bat run build_runner build
flutter.bat analyze
Set-Location ../admin
flutter.bat pub get
flutter.bat analyze
```

From `app`, preview the business app on the web with `flutter.bat run -d chrome --web-port 8080`. From `admin`, preview the seller console with `flutter.bat run -d chrome --web-port 8081`. The Android emulator can run the `app` project after Android tooling is installed. iOS is a future target; the Flutter code should remain platform-neutral, while iOS project files and release setup will be added later. The business web app includes Drift's matching `sqlite3.wasm` and worker assets; production hosting must serve WASM with `application/wasm` and be tested for offline persistence.

## Backend identity foundation (Phase 3)

Use a separate development database. Keep `DATABASE_URL`, `JWT_ACCESS_SECRET`, and bootstrap credentials on the server; never put them in either Flutter build. The database connection role must be able to create the `tentbook_api` NOLOGIN role during migration and switch to it with `SET ROLE` for tenant queries. Apply migrations in order using the runner; it records completed files in `schema_migrations`. Use a direct or session-mode PostgreSQL connection because tenant queries use transactions and a local role switch.

```powershell
Set-Location backend
$env:DATABASE_URL='postgresql://USER:PASSWORD@HOST:PORT/DATABASE?sslmode=require'
$env:JWT_ACCESS_SECRET='replace-with-at-least-32-random-bytes'
$env:ALLOWED_ORIGINS='http://localhost:8080,http://localhost:8081'
npm.cmd run migrate
$env:ADMIN_EMAIL='admin@example.com'
$env:ADMIN_PASSWORD='replace-with-a-unique-password-of-at-least-12-characters'
npm.cmd run bootstrap:admin
Remove-Item Env:ADMIN_PASSWORD
npm.cmd run dev
```

The bootstrap command creates or resets the named super admin; run it only when intended. `ALLOWED_ORIGINS` is a comma-separated list of browser origins. The API exposes `GET /health`, admin login/refresh/logout, shop list/create/read/update, and shop-note list/create endpoints under `/v1/admin`. Shop list accepts `q`, `district`, `page` and `limit` query parameters. Access tokens expire after 15 minutes; refresh tokens rotate and expire after 30 days. Shop creation and financial or license changes are restricted to a super admin; both admin roles can edit profiles and notes and view licenses and payments.

## Seller licensing and payments (Phase 5)

Run `npm.cmd run migrate --workspace backend` after updating the backend. Migration 005 permits one current license and one bound device per license. The admin console has **Licenses** and **Payments** sections. Choose a customer first. Issue a lifetime or subscription license with a start date, optional expiry and offline grace days. The key appears once and only its SHA-256 hash is stored. Renewal changes expiry and grace days; a revoked license cannot be renewed, but a new license can be issued. Regenerating a key invalidates the old key and unbinds devices. Unbinding permits activation on a replacement device.

The API provides `GET/POST /v1/admin/shops/:id/licenses`, `PATCH /v1/admin/shops/:id/licenses/:licenseId`, and `POST` actions for `revoke`, `regenerate` and `devices/:deviceId/unbind`. `POST /v1/licenses/activate` and `POST /v1/licenses/check` accept `licenseKey`, owner `phone`, `deviceId`, `platform`, and optional `deviceLabel`/`appVersion`. Activation binds one device; check requires an existing binding. A valid response includes the shop ID, type, expiry, grace days, check time and shop profile. Invalid responses include a reason such as `expired`, `revoked`, `not_started` or `device_bound`.

## Business app activation and profile (Phase 6)

Run migration 006 before starting the app. Start the API with the app web origin in `ALLOWED_ORIGINS`. Issue a license in the seller console and copy its one-time key. Start the app web build with `flutter.bat run -d chrome --web-port 8080 --dart-define=API_BASE_URL=http://localhost:3000` from `app`, then enter the key and current shop phone. For an Android device connected by ADB, use `adb reverse tcp:3000 tcp:3000` and `flutter.bat run -d <device-id> --dart-define=API_BASE_URL=http://localhost:3000`. The debug Android manifest allows local HTTP; release builds should use an HTTPS API URL. Web secure storage requires HTTPS or localhost and persists per origin, so changing the origin can require reactivation.

The app saves a verified license snapshot and device ID in secure storage and caches the shop profile in Drift. It checks validity at startup, on resume and every 15 minutes. Offline edits are allowed until the configured grace period ends; expiration, revocation and a finished grace period show read-only data. The web release build registers its own service worker and caches the shell and bundled assets for offline reload after an online visit; the API is excluded from this cache. **More → Business profile** edits name, owner, phone, address, GSTIN, UPI, invoice text and a logo up to 512 KB. Text and logo drafts stay in the outbox and sync after a valid check. `GET/PATCH /v1/app/profile` require a valid license key in `Authorization: License <key>` and the bound device ID in `X-Device-ID`; tenant RLS applies to profile reads and writes. Changing the shop phone changes the phone needed for the next license check.

## Offline sync and recovery (Phase 7)

Run migration 007 before updating the app. It creates a per-shop ordered change feed for profiles and customers. `GET /v1/sync/pull?cursor=0&limit=100` returns a page and next cursor; `POST /v1/sync/push` accepts up to 50 changes with a last-seen version. Both require the same license and device headers as the profile API. A stale customer or item edit stays in the app's outbox as a conflict. **More → Sync and backup** lets the user choose the server copy or retry their local edit. Profile drafts saved offline are sent before pulling server changes.

The app stores its cursor, pending edits and tenant rows in Drift. Export a backup from **More → Sync and backup** and save the JSON file outside the device; it includes local tenant data and unsent changes, with a 30 MB limit. Keep it private because customer and shop details, item stock and custom photos are readable in the file. The backup excludes license credentials, staff PIN verifiers and the global master catalog. To restore after reinstall, first have the seller unbind the old device, activate the same shop, then import the backup. Restore requires the same shop and a supported local schema version (2–10) and replaces that shop's local rows, so confirm before proceeding. The app checks the license and resumes sync afterward. Android and web builds use the same backup format.

## Item catalog (Phase 8)

Run migration 008 before updating the business app. It expands the master catalog to 40 common items and adds item changes to the per-shop sync feed. The app bundles small category thumbnails and seeds the catalog locally when **Items** opens, so items are available offline. Sample rates are starting values; each shop sets its own stock quantity, per-day or per-event rate, and loss charge. Search by name or category, filter by category or inactive status, and add custom items with an optional camera/gallery photo up to 512 KB. Editing or deactivating an item is saved locally first and syncs when the license and connection allow. Conflicting edits can be resolved under **More → Sync and backup**. Deactivation retains the item for future booking history.

To review manually, open **Items** on a phone-sized Android or web window and a wide web window. Search and filter the seeded items, add a custom item with a photo, edit stock/rate/loss charge, deactivate and reactivate it, then reopen offline. Reconnect and use **More → Sync and backup** to confirm the pending count falls. On a second activated device for the same shop, confirm the item appears. The catalog list uses lazy tiles for large shops; the automated repository test exercises 550 rows.

For a browser offline check, build the app with `flutter.bat build web --release`, then run `node app/tool/verify_web_offline.mjs` from the repository root. The script serves `app/build/web` locally, loads it in isolated headless Chrome, reloads offline and verifies browser storage survives. Set `CHROME_PATH` if Chrome is elsewhere. A separate Drift probe can be built with `flutter.bat build web --release -t tool/web_drift_probe.dart -o build/web_probe` from `app`; run the same script with `WEB_BUILD_DIR` pointing to `build/web_probe` and `DRIFT_PROBE=1` to check SQLite across an offline reload. Do not point backend integration tests at shared or production data.

`GET/POST /v1/admin/shops/:id/payments` lists and records manually entered charges, receipts and refunds in integer rupees. Each receipt or refund requires a payment mode; a refund cannot exceed net receipts. The balance is charges minus receipts plus refunds. History is paged at 25 entries; `GET` accepts `page`. Entries and audit events are append only. No fixed pricing is encoded.

## Customers and booking calendar (Phase 9)

Run migration 009 before updating the business app. **Bookings** opens a month calendar with per-day counts; switch to the day view for a date's list. Search the selected day's bookings by customer or venue, and filter by status. **New booking** creates a draft with a saved customer or a new customer, event dates, optional delivery/return times, venue, event type and notes. Edit the form to reschedule; confirm a draft, cancel a draft or confirmed booking with a reason, or soft-delete a booking that has not been dispatched. Cancelled bookings stay visible until deleted. Future dispatch/return/close transitions are reserved for later phases.

Bookings and customers save to Drift first and sync with the existing license-bound outbox. Stale booking edits appear under **More → Sync and backup** for conflict review. To review manually, create a draft while offline, confirm or reschedule it, restart the app, reconnect, and sync it to another activated device. Check the month count and day list in English and Hindi at phone and desktop widths. Try cancelling with and without a reason and check that deleted bookings disappear from the calendar.

## Booking items and availability (Phase 10)

Run migration 010 before updating the business app. Open a draft or confirmed booking's **Add items** action to choose from the image grid, search and filter categories, or add a one-off item with an optional photo. A one-off item can also be saved to the catalog; its initial stock is the entered quantity. Each booking line freezes its rate, loss charge, unit and pricing mode when added. The item total uses inclusive event days for per-day items and one charge for per-event items. Booking lines save offline and sync through the shop's outbox; conflicts appear under **More → Sync and backup**. Backups use local schema version 5 and still restore versions 2–4 for the same shop.

Availability subtracts quantities on overlapping **confirmed** or **dispatched** bookings. Both range ends count as overlapping days. Draft, cancelled and deleted bookings do not reserve stock. The current booking is excluded from its own availability calculation. Drafts may contain a shortage, but confirmation and rescheduling of a confirmed booking show the shortage and require a quantity or date change. Availability is computed from the device's latest local data; devices that confirm conflicting bookings before syncing may temporarily disagree. Sync both devices and review any shortage before dispatch.

For a double-booking check, set an item's stock to 10. Add 6 to a confirmed booking for January 10–12 and 5 to a draft for January 12–14. The draft should show **Short by 1** and confirmation should stop. Move the draft to January 13–14: the shortage should disappear. Move it back, reduce its quantity to 4, confirm it, then cancel the first booking: available stock on January 12 should rise from 0 to 6. Change the catalog rate afterward and verify the earlier booking line still shows its original rate. Repeat with a one-off per-day item, restart offline, then sync to a second activated device for the same shop. Check the picker in English and Hindi at phone and desktop widths.

## Dispatch (Phase 11)

Run migration 011 before updating the business app. Open a confirmed booking's **Dispatch checklist**. Check each loaded count (zero means the line was not sent), enter the customer representative's name and optionally take or choose a loading photo under 512 KB. Before Phase 15, the licensed device records the shop owner's name and current time automatically. Complete the dispatch while offline, close and reopen the app, then reconnect. **More → Sync and backup** should clear the pending dispatch; a second activated device should pull the dispatched status and counted lines. A conflicting dispatch stays in the sync screen until the server copy is chosen. After Phase 15 setup, each write requires a signed-in staff identity and server role check.

## Returns and loss (Phase 12)

Run migration 012 before updating the business app. Open a dispatched booking's **Returns and loss** screen. For each pickup, enter returned, damaged and lost counts. Damaged items are part of the returned count; lost items are separate. The screen tracks how many of each dispatched item are still out, and saves each pickup as an immutable return entry with time, owner name and optional notes. Loss charge defaults to `(damaged + lost) × the booking line's loss-charge snapshot`. Choose an override amount or waiver when needed and record a reason in the notes. The booking becomes Returned only after all dispatched counts are accounted for. Partial pickups retain Dispatched status.

Returns save in Drift while offline and sync after their dispatch. A server conflict leaves the local return visible in **More → Sync and backup**; choosing the server copy discards that local entry and reloads the server history. To check manually, dispatch four units, return two with one damaged, then return one and mark one lost. Verify the remaining count changes from four to two to zero, both entries remain in history, the booking becomes Returned, and the charges reflect the line's original loss rate or any explicit override or waiver. Reopen offline, then reconnect and check the same history on a second device. Booking bill aggregation follows in Phase 13.

## Booking finance and invoices (Phases 13–14)

Apply migrations 013 and 014 before updating the app. In **Bookings**, open **Bill and payments** for a booking, or open the **Money** tab to see dues sorted by due date and amount. Set extra charges, discount, optional GST rate and balance due date, then record advances, deposits, part or final payments manually. The app stores amounts in integer rupees and computes item charges from frozen booking line rates, loss charges from the return log, GST on the discounted subtotal, and paid/due status. These booking payments are records only: the app does not collect or process money. License charges and receipts are separate records entered in the seller admin console.

Use **Issue invoice** to freeze the current bill, customer/shop details, logo, and payment list in an immutable invoice snapshot. Each issue gets a unique invoice number; later edits or payments require a new invoice. A4 and 80 mm receipt print layouts, PDF sharing through the Android/browser share flow, and a WhatsApp due-message action are available from each issued invoice. The WhatsApp reminder uses the current balance even when an older invoice shows a historical balance. Android schedules a local reminder at about 9 a.m. one day before a future due date when notification permission is granted; inexact delivery is used so exact-alarm permission is unnecessary. Web users can send the WhatsApp reminder manually.

To review manually, create a three-day booking with a per-day item, add a damaged or lost return, set extras/discount/GST, and record an advance. Check the total and due in **Money**, issue an invoice, then record a final payment and confirm the old invoice still has its original paid/due figures. Print both layouts, share the PDF to WhatsApp on Android, and open the reminder link on web. Reopen offline, sync, and check the invoice and payments on a second activated device for the same shop. For Android notification QA, set a due date two days ahead, allow notifications, restart the app, and verify the scheduled reminder arrives the next day. No real payment transaction is performed.

## Staff, assignments and activity (Phase 15)

Apply migration 015 before updating the business app. On the activated device, open **More → Staff**, set the owner's 6–12 digit PIN and sign in. This turns on staff authentication for that shop. Create manager or staff accounts with separate PINs. Assign a confirmed or dispatched booking to a staff member from the staff screen. Staff administration and assignment changes require a connection; PINs are hashed on the server and are never put in the sync outbox or backup. The signed-in owner can change their PIN in **Staff**; changing a PIN, role or active status invalidates earlier staff tokens. The owner can reset a manager or staff PIN by editing that account.

Owner has full access. Manager can use booking, catalog and finance workflows and manage staff assignments, but cannot edit business profile or license settings or open the owner-only activity log. Staff sees only assigned bookings, item names and counts, and can record dispatch and returns. Staff cannot request the full sync feed, shop profile or finance data from the API. After owner PIN setup, business API requests require `X-Staff-Token` in addition to the license and device headers. The server verifies the token's shop, active account and credential version on every request; staff dispatch and return pushes also check the current assignment. Before owner PIN setup, the existing licensed owner workflow remains available for migration.

The roster and a device-local PIN verifier are kept in secure storage so a previously signed-in person can sign in offline. A device needs one online roster check after this update before it can open the business data. Staff assignments are cached in Drift without prices, and staff dispatch/return actions are saved in Drift and the outbox for later sync. An offline sign-in has no server token: reconnect and sign in online before pending actions can upload. Deactivation or removal of an assignment blocks the API immediately, while an offline device learns about it on its next successful check. A rejected action stays visible under **Pending sync** on the staff screen; reconnect and choose **Discard local action and refresh** to use the server state. The owner activity log is fetched from the server and cached for offline reading. Backup schema v10 includes the staff task cache and pending actions; older v2–v9 backups still restore for the same shop.

Manual review: create one owner, one manager and one staff account; sign out and back in with each PIN in English and Hindi at phone and desktop widths. Confirm manager cannot open settings, while staff sees only their assigned booking and no Money tab or prices. Dispatch and partially return that booking offline, restart, sign in with the cached PIN, reconnect, sign in online and verify the actions and actor IDs in the activity log. Unassign or deactivate the staff member on another session and verify the server rejects their next write. Repeat on a second shop to confirm assignments and PIN sessions cannot cross shops.

## Reports and dashboard (Phase 16)

Open **More → Reports** as the owner or a manager. Choose this month, all time, or an inclusive custom date range. Booking counts and billed totals use the event start date. Payments received use the payment date, while item movement and loss charges use dispatch and return dates. Open and overdue balances are the current balance of non-cancelled bookings whose event starts in the selected period; the Home dues card shows the current balance across all non-cancelled bookings. Therefore billed, received, and open figures for a period do not have to sum to one another when payment dates and event dates differ. Draft bookings are included in bills, matching the Money tab. Cancelled bookings remain in the status count but do not contribute to billed or due totals. Overpayments do not add a negative open balance.

The screen shows status counts, dispatch and return visits, per-item dispatched/returned/damaged/lost quantities and loss charges, top items by dispatched quantity, top customers by billed amount, and payments by mode. The visible lists are shortened for readability; **Export CSV** and **Export PDF** include the complete period data. CSV amounts are integer INR rupees with fixed columns for spreadsheet import. Reports are computed from this shop's local Drift data, so they work offline and update after local edits or sync. No new server or local migration is needed.

Manual review: create an event with a two-day per-day line, dispatch two units, return one and mark one lost with an override charge, record one payment before month end and another next month, then open Reports. Compare the bill with Money, the item counts with the dispatch/return histories, and the dated payment total with the payment list. Check Home's today counts and dues, switch English/Hindi, change the period, and open both CSV and PDF on Android and web. Reconnect and sync to a second device to confirm the same totals after pull.

Visual review: compare the app at a 390×844 logical-pixel viewport with the 12 frames in the root UI PDF. Check Inter headings at 22 px, 12–16 px body and form text, warm canvas, orange actions, white cards, date badges, status pills, and the five-icon bottom bar. Repeat the activation, booking, item, dispatch, return, bill, dues, report and staff flows in Hindi and at a wide browser width to catch overflow or clipped actions. Review the separate admin login and customer workspace at phone and desktop widths too. The PDF uses sample data, so compare hierarchy and spacing against equivalent real records.

## Seller admin tools (Phase 17)

Apply migration 016 before using the new tools. In the seller console, open **Overview** for issued, active and expired license counts, bound devices, recent device activity, open tickets, seller balance and district distribution. Open **Tools** to filter support tickets, edit a master item (including one of the bundled category illustrations), set Android/web minimum versions and update messages, schedule an announcement for all shops or selected shops, and review the audit log. Only a super admin can change the catalog, versions and announcements or view the audit log. Support/sales can manage notes and view the support queue.

For manual review, create two shops and activate each app. Publish a targeted announcement for one shop and a global announcement; check Home and More online, then reopen offline to confirm the cached announcements remain readable. Add a master item and verify both apps receive it without changing their existing shop rates or stock. Archive a master and verify existing shop items and booking snapshots remain intact. Set a minimum version above the installed app, check that the configured update message appears and editing pauses, then restore the rule to the installed version. Create and resolve a support note; confirm the queue shows last app version, last sync and booking count. Check the console at narrow phone and wide desktop widths. These live device/browser flows were not performed during local automated verification.

The master item illustration selector uses the eleven images bundled in the business app. New custom image uploads and automatic commission calculations are not part of this phase; the current seller ledger remains manual because pricing and commission rules have not been set.

## Supabase development project and physical Android device

For a new Supabase project, copy its **Session pooler** PostgreSQL URI from **Connect** into a gitignored `backend/.env` as `DATABASE_URL=...`. Replace the entire `[YOUR-PASSWORD]` placeholder, including brackets, and percent-encode password characters that have a special meaning in URLs. The session pooler is needed because tenant queries use transactions and `SET LOCAL ROLE`. Add `JWT_ACCESS_SECRET` (at least 32 random bytes), `ADMIN_EMAIL`, and `ADMIN_PASSWORD` (at least 12 characters) to that same local file; do not commit it. Apply migrations with `npm.cmd run migrate --workspace backend`, then create the first seller account with `npm.cmd run bootstrap:admin --workspace backend`. Run integration tests only on a disposable local database, never on the Supabase project.

Start the API with those environment variables loaded and `npm.cmd run start --workspace backend`. A local Android debug build can connect through USB with `adb reverse tcp:3000 tcp:3000` and `flutter.bat build apk --debug --dart-define=API_BASE_URL=http://localhost:3000` from `app`; install `app/build/app/outputs/flutter-apk/app-debug.apk` with `adb install -r`. The app needs a shop and license issued through the seller console to activate. ADB forwarding works only while the device is connected; a standalone phone install needs a hosted HTTPS API and a build using that URL.

Run the admin console with `flutter.bat run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000` from `admin`. Its session stays in memory and a page reload requires sign-in again. For a production build, pass the HTTPS API URL with `--dart-define=API_BASE_URL=...` and add the admin origin to `ALLOWED_ORIGINS`.

Run `npm.cmd test --workspace backend` for the password test. Set `TEST_DATABASE_URL` to a disposable PostgreSQL database before the same command to run the API, two-shop RLS, licensing and payment integration tests. Those tests apply all migrations and create test rows, so do not point them at shared or production data. No Supabase project or secrets are included in the repository. First-time dependency installation needs network access.
