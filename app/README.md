# TentBook app

Flutter business app targeting Android and responsive web now, with iOS planned later. The Phase 1 shell is provisional. Phase 2 will apply the user-provided PDF reference and add English/Hindi localization; feature work follows the [small-phase plan](../docs/development-plan.md).

Local persistence is defined in `lib/core/database/app_database.dart`. Generate its Drift code after dependency installation with `dart run build_runner build`. The web build includes the matching Drift 2.35.4 `sqlite3.wasm` and `drift_worker.dart.js` files in `web/`.

```powershell
flutter.bat pub get
dart.bat run build_runner build
flutter.bat run -d chrome
```
