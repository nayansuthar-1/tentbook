# Phase 1 review

## Files created or changed

- Root: `README.md`, `package.json`, `package-lock.json`, `.gitignore`, `MEMORY.md`.
- Backend: `backend/package.json`, `backend/.env.example`, `backend/src/server.js`, `backend/migrations/001_initial.sql`.
- Business app: Flutter-generated Android and web project files, `app/pubspec.yaml`, `app/pubspec.lock`, `app/lib/main.dart`, `app/lib/core/app_strings.dart`, `app/lib/core/app_theme.dart`, `app/lib/core/database/app_database.dart`, `app/lib/features/home/home_screen.dart`, `app/test/foundation_test.dart`, Drift web WASM and worker assets, `app/README.md`.
- Admin console: Flutter-generated web project files, `admin/pubspec.yaml`, `admin/pubspec.lock`, `admin/lib/main.dart`, `admin/lib/core/admin_strings.dart`, `admin/lib/core/admin_theme.dart`, `admin/lib/features/shell/admin_home_screen.dart`, `admin/test/responsive_shell_test.dart`, `admin/README.md`.
- Docs: `docs/architecture.md`, `docs/data-model.md`, `docs/setup.md`, this review.

Generated `app/lib/core/database/app_database.g.dart` is ignored. Recreate it with `dart run build_runner build` before analysis or builds on a fresh checkout.

## Checks completed

- PostgreSQL 18: `001_initial.sql` applied cleanly to a temporary database. All 23 tables had row-level security enabled. The temporary server and database files were removed afterward.
- Flutter business app: Drift code generation, `flutter analyze`, `flutter test` (local database opens and responsive shell), and release web build passed.
- Flutter admin console: `flutter analyze`, `flutter test` (responsive shell), and release web build passed.
- Backend: `npm install` completed and `npm run check` passed.

## Run and verify

Follow `docs/setup.md` for installation and run commands. For a manual Phase 1 check:

1. Open the business app at phone width and desktop width. Confirm bottom navigation becomes a side rail, cards remain readable, and each tab opens its empty state.
2. Open the admin console at phone width and desktop width. Confirm the same adaptive navigation and readable section cards.
3. On the business web app, check that `sqlite3.wasm` is served as `application/wasm` when the local database is connected to the UI. Test offline reload and persistence in Phase 7 before claiming full web offline support.
4. Review `docs/data-model.md` and the SQL migration, especially tenant keys, license fields and integer-rupee treatment. No Supabase project has been modified.

Phase 1 is a scaffold and schema. The API, authentication, sync, real catalog and booking flows are planned for later phases.
