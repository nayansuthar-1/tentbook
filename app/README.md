# TentBook app

Flutter business app for Android and responsive web, with an iOS project awaiting Mac build validation. The app uses the user-provided PDF as a changeable visual reference. The app supports English and Hindi, with language choice saved locally. Bookings, inventory, dispatch, returns and finance work offline and sync when connected. The iOS project and Mac-only build/device steps are in [the iOS guide](../docs/ios.md).

After license verification, the app fetches seller announcements, minimum-version policy and master catalog updates. Announcements remain cached for offline reading. New catalog entries get a shop item copy; existing shop rates, stock and booking snapshots stay as the shop set them. A seller archive removes the item from future seeds while retaining existing shop records. When an administrator raises the minimum app version, license checks show the configured update message and pause editing until the app is updated.

Local persistence is defined in `lib/core/database/app_database.dart`. Generate its Drift code after dependency installation with `dart run build_runner build`. The web build includes the matching Drift 2.35.4 `sqlite3.wasm` and `drift_worker.dart.js` files in `web/`.

```powershell
flutter.bat pub get
dart.bat run build_runner build
flutter.bat run -d chrome
```

Run on a connected Android phone with `flutter.bat run -d <device-id> --dart-define=API_BASE_URL=https://YOUR_API`. For local API testing, use `adb reverse tcp:3000 tcp:3000` and build with `--dart-define=API_BASE_URL=http://localhost:3000`. Activation needs a key issued in the seller console and the shop's current phone number. The key and device ID are saved in secure storage; the shop profile is cached in Drift. The web build registers `offline_service_worker.js` to cache its shell and bundled assets for an offline reload after the first online visit. One active device can use each license until the seller unbinds it. **More → Business profile** edits shop details and a logo offline; both sync after a successful license check. **More → Sync and backup** shows pending changes and conflicts, starts a check, and exports or restores a same-shop JSON backup. Keep the backup outside the device and private. It does not include the license key or device ID; after reinstall, ask the seller to unbind the old device, activate again, then restore. An expired, revoked or grace-ended license keeps cached data readable while disabling edits. Select **More → Language** to switch between English and Hindi. `flutter.bat gen-l10n` regenerates the localized Dart files after editing `lib/l10n/*.arb`.

For a confirmed booking, **Dispatch checklist** records the loaded count for each item, the signed-in actor, the customer representative, an automatic timestamp and an optional loading photo. Counts may be lower than booked; enter zero for an unshipped line. The dispatch saves locally and queues one atomic sync operation. After owner PIN setup in **More → Staff**, writes also require a staff session. Assigned staff use a separate booking view without finance and can queue dispatch or return actions offline.
