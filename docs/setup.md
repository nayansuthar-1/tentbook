# Local setup (Phase 1)

Requirements: Node.js 20+, npm, Flutter SDK with Android and web tooling. A Supabase project is needed from Phase 3 onward in the revised plan.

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

Apply `backend/migrations/001_initial.sql` to a development Supabase Postgres database before Phase 3 API work. Never use a production project for local development. First-time dependency installation needs network access. The Phase 1 shells do not yet provide working business flows.
