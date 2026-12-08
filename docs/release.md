# Release readiness

TentBook has three deployable parts: the Node API, the business Flutter app (Android and web), and the seller Flutter web console. Build the clients only after an HTTPS API is available and PostgreSQL migrations 001–016 have run. The API needs a direct or session-mode Supabase PostgreSQL connection; transaction pooling is unsuitable for its tenant role switching.

The separate [iOS guide](ios.md) covers the new Runner project, macOS simulator build, Apple signing and device QA. iOS binary validation is pending.

## Build and signing

The Android application ID is `com.nayansuthar.tentbook`. This differs from the earlier debug ID `com.example.tentbook_app`, so Android installs it as a separate app. Before replacing the old debug app, export a backup from **More → Sync and backup**. Restore only after activating the new app for the same shop; the seller may need to unbind the old device. Keep the old install until data and pending changes have been checked.

Create a private Android release keystore and keep it outside Git. Put `app/android/key.properties` in the following format (the file and `*.jks` are ignored):

```properties
storeFile=D:/private/tentbook-release.jks
storePassword=YOUR_PRIVATE_STORE_PASSWORD
keyAlias=tentbook
keyPassword=YOUR_PRIVATE_KEY_PASSWORD
```

Back up the keystore and passwords securely. Future Android updates must use the same signing key. Increase `version` in `app/pubspec.yaml` for every release. The default `1.0.0+1` is a starting value, not a release history.

From the repository root, run the release gate with the actual HTTPS API base URL:

```powershell
$env:ANDROID_HOME='C:\Android\Sdk'
.\tool\build_release.ps1 -ApiBaseUrl 'https://api.example.com'
```

It runs backend syntax and tests, Flutter analysis and tests for both clients, builds both web targets and a signed Android APK, checks the business web app's offline reload, verifies the APK signature, and prints its SHA-256 digest. Backend integration tests need `TEST_DATABASE_URL` set to a **disposable local** PostgreSQL database. Never run those tests against Supabase or shared data. The gate rejects HTTP endpoints and a missing signing file; both clients also reject an HTTP API at release startup.

Artifacts are `app/build/app/outputs/flutter-apk/app-release.apk`, `app/build/web`, and `admin/build/web`. The APK can be installed with `adb install -r`. A QA APK signed with a temporary key proves installability but cannot update the production package and must not be distributed as the production release.

## Hosting and rollout

1. Deploy the API with a private `DATABASE_URL`, at least 32 random bytes for `JWT_ACCESS_SECRET`, and `ALLOWED_ORIGINS` listing the exact HTTPS business and seller web origins. Run `npm.cmd run migrate --workspace backend` before using the new clients. As of Phase 17, migrations 015 and 016 had not been applied to the configured Supabase project; confirm `schema_migrations` before launch.
2. Serve the two web builds on separate HTTPS origins. Serve `.wasm` as `application/wasm`; support service workers and persistent browser storage. The business app's service worker caches only its own static app assets. Deploy a new service worker cache version with each web release. Do not cache `/v1/` API responses at the host or CDN.
3. Build each client with the same public HTTPS API URL. A URL is compiled into the client; changing it requires a new client build. The API and web origins must be reachable from user devices. The repository does not contain hosting credentials or a deployed API endpoint.
4. Install the signed APK on a clean Android device and activate a test shop. Confirm the seller console can issue a license and the business app can sync. Then roll out to production users. Keep the prior signed APK and web build for rollback; do not roll back a database migration without a tested data plan.

## Final manual QA

Automated checks cover the core calculations and permissions, but complete this matrix on a low-end Android phone and real browsers before distribution:

| Area | Check |
| --- | --- |
| Accessibility and Hindi | At 390 px phone width and a wide browser, switch English/Hindi; use large system text, TalkBack or a screen reader, and keyboard navigation. Check activation, calendar, item picker, dispatch, return, Money, invoice, reports, staff, and seller forms for clipped labels, focus order, and usable touch targets. |
| Android performance | On a device with limited memory, import or create 500+ items and 100+ bookings. Measure cold start, catalog search, calendar scrolling, invoice export, and offline restart; check for stutter, crashes, and storage growth. Record device model, Android version, timings, and any failed action. |
| Web offline | Visit online, reload offline, create or edit data, close and reopen the browser, reconnect and sync. Repeat after deploying an updated web bundle. Confirm the new shell loads and old data remains. Test Chrome and one other supported browser on phone and desktop. |
| Security and recovery | Confirm HTTP API builds are rejected, no credentials appear in web assets, a shop cannot read another shop's rows, staff cannot open finance, revoked licenses become read-only after the next check, and a same-shop backup restores after a clean install. Keep backup files private. |
| Device integrations | Verify Android notification permission and next-day due reminder delivery, camera/gallery selection, A4 and receipt print, PDF share and WhatsApp target, app upgrade with the same signing key, and foreground/background sync. |

Document the result, build SHA-256, API URL, migration version, device/browser versions and known issues before handing an artifact to users. There is no connected Android device or production hosting target in this workspace, so these live checks require a later environment-specific pass.
