# TentBook app

Flutter business app targeting Android and responsive web now, with iOS planned later. Phase 2 applies the user-provided PDF as a changeable visual reference. The shell, home dashboard, empty states and activation preview support English and Hindi. Language choice is saved locally. Real activation, bookings, inventory and finance follow the [small-phase plan](../docs/development-plan.md).

Local persistence is defined in `lib/core/database/app_database.dart`. Generate its Drift code after dependency installation with `dart run build_runner build`. The web build includes the matching Drift 2.35.4 `sqlite3.wasm` and `drift_worker.dart.js` files in `web/`.

```powershell
flutter.bat pub get
dart.bat run build_runner build
flutter.bat run -d chrome
```

Run on a connected Android phone with `flutter.bat run -d <device-id>`. Select **More → Language** to switch between English and Hindi. `flutter.bat gen-l10n` regenerates the localized Dart files after editing `lib/l10n/*.arb`.
