# Local setup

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
$env:ALLOWED_ORIGINS='http://localhost:8081'
npm.cmd run migrate
$env:ADMIN_EMAIL='admin@example.com'
$env:ADMIN_PASSWORD='replace-with-a-unique-password-of-at-least-12-characters'
npm.cmd run bootstrap:admin
Remove-Item Env:ADMIN_PASSWORD
npm.cmd run dev
```

The bootstrap command creates or resets the named super admin; run it only when intended. `ALLOWED_ORIGINS` is a comma-separated list of browser origins. The API exposes `GET /health`, admin login/refresh/logout, shop list/create/read/update, and shop-note list/create endpoints under `/v1/admin`. Shop list accepts `q`, `district`, `page` and `limit` query parameters. Access tokens expire after 15 minutes; refresh tokens rotate and expire after 30 days. Shop creation is restricted to a super admin; both admin roles can edit profiles and add notes. The API does not yet issue app/device credentials; activation is Phase 6.

Run the admin console with `flutter.bat run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000` from `admin`. Its session stays in memory and a page reload requires sign-in again. For a production build, pass the HTTPS API URL with `--dart-define=API_BASE_URL=...` and add the admin origin to `ALLOWED_ORIGINS`.

Run `npm.cmd test --workspace backend` for the password test. Set `TEST_DATABASE_URL` to a disposable PostgreSQL database before the same command to run the API and two-shop RLS integration test. That test applies all migrations and creates test rows, so do not point it at shared or production data. No Supabase project or secrets are included in the repository. First-time dependency installation needs network access.
