# TentBook seller console

Separate responsive Flutter Web project. The console supports admin sign-in, customer search and district filtering, shop profile creation/editing, internal seller notes, license lifecycle and a manual seller payment ledger. The [small-phase plan](../docs/development-plan.md) records the remaining work.

```powershell
flutter.bat pub get
flutter.bat run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000
```

Start the backend first and include `http://localhost:8081` in its `ALLOWED_ORIGINS`. Sign in with a bootstrapped admin account. `super_admin` can add shops, manage licenses and record charges, receipts and refunds. Both admin roles can update profiles, add seller notes and view license and payment history. A license key is displayed only when issued or regenerated; copy it before closing the dialog. The console keeps its session in memory, so a page reload requires sign-in again. Use HTTPS and the deployed API URL for production builds.
