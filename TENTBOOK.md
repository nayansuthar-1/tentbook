# MASTER PROMPT: Tent House Manager (Flutter app + Node.js backend + Admin Console)

You are a senior full-stack engineer. Build the complete product described below, step by step, in a clean monorepo. Before writing code, read this whole brief, propose the folder structure and data model, then implement phase by phase. After each phase, run and test it, and fix errors before moving on.

## 1. THE PROBLEM

Tent houses in small towns and villages of Rajasthan and Gujarat rent out tents, chairs, tables, utensils (degs, plates, glasses), gas burners, generators, lighting, sound systems and decoration items for weddings, feasts and functions.

Today they run everything on paper and memory:
- A paper list is made at dispatch, and counting at return is rushed and disputed.
- Lost or damaged items are written off or argued over, costing the owner a large amount every year.
- The same items get double-booked on peak wedding dates, or a booking is forgotten.
- Advance, deposit, balance and due dates are tracked in a notebook.
- The owner can't see what his workers dispatched when he is away.

These are small business owners with limited tech comfort and often poor internet. The app must be very simple, fast, and work offline.

## 2. THE SOLUTION

A mobile app (Android first) for the tent house owner and his staff to manage bookings, dispatch and return of items, payments and invoices, plus a separate web Admin Console that WE (the software seller) use to sell, license and support the app.

Commercial model: NOT decided yet. The system must support both a lifetime license and a subscription license. Do not hard-code any price or plan. The Admin Console decides, per customer, the license type (lifetime or subscription), the start date, and an optional expiry date. The app only checks whether its license is valid.

## 3. TECH STACK

- Mobile app: Flutter (null-safe), Riverpod for state management, go_router, Drift (SQLite) for local DB, Dio for networking.
- Backend: Node.js + Express + MongoDB (Mongoose), JWT auth, Zod for validation.
- Admin Console: React + Vite + Tailwind (or Next.js), talking to the same backend.
- Image storage: local storage in the app, Cloudinary or an S3-compatible bucket for synced images.
- PDF: `pdf` + `printing` packages in Flutter.
- Monorepo folders: `/app`, `/backend`, `/admin`, `/docs`.
- Use clean architecture, small files, meaningful names, and no hard-coded strings or colors (use theme and constants).

## 4. KEY DESIGN RULES

1. OFFLINE-FIRST: the app must be fully usable with no internet. All data is stored locally and synced to the backend when the internet is available (queue-based sync, last-write-wins by updatedAt, soft deletes).
2. EXTREMELY SIMPLE UI: large buttons, big text, minimal typing, icon and image based. A person with basic phone skills should use it without training.
3. No voice features and no multi-language system. English UI only, with strings kept in one constants file.
4. All money in INR, stored as integers, formatted with Indian grouping (₹1,25,000).
5. Every list has search and filters, and every create/edit form has validation.

## 5. MOBILE APP FEATURES

### 5.1 Onboarding and license
- First launch: the owner enters the license key issued from the admin console plus his phone number. The app verifies it online once, binds it to the device, then works offline.
- The app re-checks license status in the background whenever it is online. If a license is expired or revoked, show a clear screen explaining this and how to contact support. Keep existing data safe and readable (export allowed) even when blocked.
- A grace period (configurable from the admin console) for offline devices before the license check must succeed.
- License transfer to a new phone: admin unbinds the old device, then the owner activates on the new one.
- Business profile: shop name, logo, owner name, phone, address, GSTIN (optional), UPI ID (optional), invoice footer text and terms.

### 5.2 Item catalog (inventory master)
- Pre-seeded catalog of common tent house items, each with a bundled image, default name, unit and sample rate. Examples: plastic chair, steel chair, round table, dining table, tent pole, tent cloth (shamiyana), carpet, deg (various sizes), kadhai, plate, glass, spoon, gas burner, gas cylinder, generator, light set, speaker, mic, stage, sofa, flower decoration items.
- Owner can set: total stock quantity, rental rate per unit (per day or per event), and loss/damage charge per unit.
- Owner can ADD A CUSTOM ITEM: name in his own words, photo from camera or gallery, unit, stock, rate, loss charge.
- Edit, deactivate (soft delete) and search items. Show the available stock for any selected date range.

### 5.3 Booking calendar (full CRUD)
- Month and day calendar views showing bookings as colored markers, with a count per date. Tapping a date lists that day's bookings.
- Create booking: customer name, phone, address/venue, event type (wedding, mundan, feast, other), event start and end date, delivery date/time, expected return date, notes.
- Edit, cancel (with reason), reschedule and delete (soft delete) a booking.
- Booking status flow: Draft -> Confirmed -> Dispatched -> Returned -> Closed (and Cancelled).
- Double-booking protection: when items are added to a booking, check availability for the date range and show a clear warning listing which items are short and by how many.
- Customer quick-pick from past customers.

### 5.4 Dispatch (items going out)
- Inside a booking, the "Add items" screen shows the catalog as an image grid. The user taps an item and enters only the quantity. Selected items appear in a summary list with quantity, rate and amount.
- Also allow adding a one-off item manually (name + optional image + quantity + rate), with an option to save it to the catalog.
- A dispatch checklist screen with counts. Record the staff member who dispatched and the customer representative's name. Optional photo proof of the loaded items.
- Dispatch timestamp and staff name are stored automatically.

### 5.5 Return (items coming back)
- Return checklist per booking: for each item show the dispatched qty, then the user enters the returned qty. The app auto-calculates MISSING and DAMAGED quantities.
- Record damaged qty and lost qty separately. Auto-calculate the loss/damage charge from the item's loss rate, and allow the owner to override it.
- Allow partial returns (items returned on different days) with a log of each return entry.
- Add the loss/damage charge to the booking's final bill, with the option to waive it.

### 5.6 Finance
- Per booking: items total, extra charges (transport, labour, etc.), discount, GST (optional toggle), grand total.
- Payments: record advance, deposit, partial payments and final payment, each with date, amount, mode (cash/UPI/bank) and note. Auto-calculate PAID and DUE.
- Due date for the balance, with a status of Pending, Partially Paid, Paid or Overdue.
- Invoice generation with the shop's logo and details, customer details, itemized list, charges, loss/damage charges, payments received, balance due and terms. Auto-numbered invoices.
- SEND INVOICE ON WHATSAPP: generate the PDF and share it through the Android share intent / WhatsApp deep link to the customer's number, with a prefilled message (customer name, total, paid, due, due date).
- PRINT / SAVE PDF: use the printing package to print or save the invoice as a PDF. Support A4, and a 58mm/80mm thermal receipt format if feasible.
- Payment reminder: a button to send a WhatsApp reminder message for dues, and a local notification a day before the due date.
- Dues screen: all customers with pending balances, sorted by due date and amount.

### 5.7 Reports
- Items given and received: per item and per date range, showing dispatched, returned, missing and damaged.
- Loss report: which items are lost or damaged most, with total loss value, per month.
- Booking report: number of bookings, peak dates, underused dates.
- Finance report: revenue, advance collected, dues pending, collection by payment mode, by month.
- Top customers and top-earning items.
- Export any report as PDF or CSV and share it.
- A simple home dashboard: today's dispatches, today's returns, upcoming bookings, total dues, low-availability warnings.

### 5.8 Staff management
- Owner can add staff (name, phone, role, PIN). Roles: Owner (full access), Manager (everything except license, settings and report export), Staff (can only dispatch/return and view assigned bookings, no finance visibility).
- Staff log in with a PIN on the same device or on their own device linked to the same shop.
- Activity log: who created, dispatched, returned, edited or deleted what, and when. The owner can view this log.
- Staff can be deactivated at any time.

### 5.9 Backup and sync
- Auto-sync to the backend when online, plus manual "Backup now" and "Restore" so that data survives phone loss or change.

## 6. ADMIN CONSOLE (separate web app, for us)

Roles: Super Admin, and an optional Support/Sales role with limited access.
- Login with email + password + JWT, with refresh tokens.
- Customers (tent houses): add/edit with shop name, owner, phone, town, district, notes.
- License management: generate a license key per customer; choose license type (lifetime or subscription), start date, and optional expiry date; renew or extend; bind to device; view activation status and device info; revoke; unbind device (for phone change); regenerate key. All license behavior must be driven by these fields, with no pricing logic in the code.
- Payment tracking (generic): record payments received from a customer (amount, mode, date, reference, note), pending balance, instalments, and receipts. Amounts are entered manually, with no fixed plan prices.
- Sales dashboard: total licenses issued, active vs expired, activations, active users, by town/district, and by salesperson or referrer (with commission tracking).
- Support: view a customer's sync status and last sync time, last app version, basic usage stats (bookings count), and add support notes/tickets.
- Catalog management: add or update the master item catalog (names, images, default units) that is delivered to all apps.
- App version control: set the minimum supported app version and a force-update message.
- Announcements: in-app notices to all or selected shops.
- Audit log of all admin actions.

## 7. BACKEND REQUIREMENTS

- REST API with versioning (`/api/v1`), JWT auth, role-based access, rate limiting, helmet, CORS and input validation.
- Models: AdminUser, Shop, License, Device, Staff, Item, MasterItem, Customer, Booking, BookingItem, DispatchRecord, ReturnRecord, Payment, Invoice, ActivityLog, Announcement, AppVersion, SupportNote, AdminPayment.
- Multi-tenant: every record is scoped by `shopId`, and a shop can never access another shop's data.
- License verification endpoint returns: valid/invalid, type, expiry, grace days, and device binding status.
- Sync endpoints: `POST /sync/push` and `GET /sync/pull?since=timestamp`, with conflict handling by `updatedAt`.
- Image upload endpoint with size limits and compression.
- Seed script: creates the master catalog with at least 40 common items and a demo admin account.
- Unit tests for license verification (lifetime, subscription, expired, revoked), availability check logic and payment calculations.

## 8. DATA RULES AND CALCULATIONS

- Availability of an item on a date range = total stock - sum of quantities in overlapping bookings with status Confirmed or Dispatched.
- Item amount = qty x rate x number of days (or per event, based on the item's pricing mode).
- Missing qty = dispatched qty - returned qty. Loss charge = (lost + damaged qty) x loss rate.
- Due = grand total - total payments. Overdue if due > 0 and today > due date.
- Use soft deletes everywhere, and never hard-delete financial records.

## 9. NON-FUNCTIONAL REQUIREMENTS

- Works on low-end Android phones (2GB RAM), with a small APK size and fast startup.
- Optional app lock with a PIN or fingerprint.
- Secure storage for tokens, and an encrypted local DB if feasible.
- Handles large item lists (500+ items) smoothly with lazy loading and cached images.
- Clear error messages and empty states, with a short in-app tutorial on first use.

## 10. DELIVERABLES AND ORDER OF WORK

Phase 1: Project setup, monorepo, data models, DB schema, folder structure. Show me this and wait for approval.
Phase 2: Backend core (auth, shops, licenses, devices, staff) + Admin Console (login, customers, licenses, payments).
Phase 3: Flutter app (onboarding/license, item catalog, custom items with images).
Phase 4: Booking calendar CRUD with availability checks.
Phase 5: Dispatch and return flows.
Phase 6: Finance (payments, invoices, PDF, print, WhatsApp share, dues).
Phase 7: Reports and dashboard.
Phase 8: Staff roles, activity log, sync and backup.
Phase 9: Testing, polish, release APK build, and README and setup docs in `/docs`.

For every phase: list the files you created, how to run it, and what to test manually. Ask me if any requirement is ambiguous. Do not add features that are not in this brief.