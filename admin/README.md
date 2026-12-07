# TentBook seller console

Separate responsive Flutter Web project. The console supports admin sign-in, customer search and district filtering, shop profiles, seller notes, licenses and manual seller payments. The overview shows license, activation, support and district totals. Admin tools cover support status and device telemetry, master catalog edits, app minimum versions, scheduled or targeted announcements, and audit history. The [development plan](../docs/development-plan.md) records the remaining work.

```powershell
flutter.bat pub get
flutter.bat run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000
```

Start the backend first and include `http://localhost:8081` in its `ALLOWED_ORIGINS`. Sign in with a bootstrapped admin account. `super_admin` can add shops, manage licenses and payments, edit the master catalog and version rules, publish announcements, and review audit history. Both admin roles can update profiles, add seller notes, view support tickets and read the catalog. A license key is displayed only when issued or regenerated; copy it before closing the dialog. The console keeps its session in memory, so a page reload requires sign-in again. Use HTTPS and the deployed API URL for production builds.
