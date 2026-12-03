# TentBook seller console

Separate responsive Flutter Web project. The Phase 4 console supports admin sign-in, customer search and district filtering, shop profile creation/editing, and internal seller notes. License and payment flows follow the [small-phase plan](../docs/development-plan.md).

```powershell
flutter.bat pub get
flutter.bat run -d chrome --web-port 8081 --dart-define=API_BASE_URL=http://localhost:3000
```

Start the backend first and include `http://localhost:8081` in its `ALLOWED_ORIGINS`. Sign in with a bootstrapped admin account. `super_admin` can add shops; both admin roles can update profiles and add seller notes. The console keeps its session in memory, so a page reload requires sign-in again. Use HTTPS and the deployed API URL for production builds.
