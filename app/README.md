# TentBook app

Flutter business app targeting Android and responsive web now, with iOS planned later. The app uses the user-provided PDF as a changeable visual reference. The shell, activation, home dashboard, business profile and empty states support English and Hindi. Language choice is saved locally. Bookings, inventory and finance follow the [small-phase plan](../docs/development-plan.md).

Local persistence is defined in `lib/core/database/app_database.dart`. Generate its Drift code after dependency installation with `dart run build_runner build`. The web build includes the matching Drift 2.35.4 `sqlite3.wasm` and `drift_worker.dart.js` files in `web/`.

```powershell
flutter.bat pub get
dart.bat run build_runner build
flutter.bat run -d chrome
```

Run on a connected Android phone with `flutter.bat run -d <device-id> --dart-define=API_BASE_URL=https://YOUR_API`. Use `--dart-define=API_BASE_URL=http://localhost:3000` for local web development. Activation needs a key issued in the seller console and the shop's current phone number. The key and device ID are saved in secure storage; the shop profile is cached in Drift. The web build registers `offline_service_worker.js` to cache its shell and bundled assets for an offline reload after the first online visit. One active device can use each license until the seller unbinds it. **More → Business profile** edits shop details and a logo offline; both sync after a successful license check. The Phase 7 customer repository supports offline create/edit/delete and conflict review; customer screens arrive in Phase 9. **More → Sync and backup** shows pending changes and conflicts, starts a check, and exports or restores a same-shop JSON backup. Keep the backup outside the device and private. It does not include the license key or device ID; after reinstall, ask the seller to unbind the old device, activate again, then restore. An expired, revoked or grace-ended license keeps cached data readable while disabling edits. Select **More → Language** to switch between English and Hindi. `flutter.bat gen-l10n` regenerates the localized Dart files after editing `lib/l10n/*.arb`.
