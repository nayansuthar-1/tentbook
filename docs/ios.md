# iOS build and device review

The Flutter business app now has an iOS Runner project for iPhone and iPad. Its bundle identifier is `com.nayansuthar.tentbook`, its minimum deployment target is iOS 13, and it uses the same English/Hindi UI, local database, sync protocol and TentBook icon as Android and web. The seller console remains web only.

## Build on a Mac

This Windows workspace can generate and analyze the shared Flutter code, but it cannot compile Xcode targets or run an iOS Simulator. Use a Mac with a current Flutter SDK, Xcode and an iOS Simulator. Flutter 3.44 generated the Runner with Swift Package Manager; Xcode/Flutter may use CocoaPods for a plugin that does not support Swift packages. [Flutter's iOS setup guide](https://docs.flutter.dev/platform-integration/ios/setup) covers the Mac tooling.

From `app` on the Mac:

```sh
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
flutter build ios --debug --simulator --no-codesign --dart-define=API_BASE_URL=https://api.example.invalid
```

From the repository root, `bash tool/verify_ios.sh` runs the same checks with a debug simulator build. Pass the actual HTTPS API URL as its first argument to use that URL in the simulator build.

The manually triggered GitHub Actions **iOS simulator build** workflow runs this script on a macOS runner and uploads the unsigned simulator app for review. It does not sign an IPA or publish anything. Trigger it from the repository's Actions tab after the iOS changes are on GitHub; no Apple credentials are needed for this compile check.

The placeholder URL only checks compilation. A usable app needs the hosted HTTPS API and the exact URL passed with `--dart-define=API_BASE_URL=...`. The iOS project does not grant an HTTP transport exception. The server already accepts `ios` devices and has an iOS minimum-version policy.

For a physical device or TestFlight, register `com.nayansuthar.tentbook` with the Apple Developer account, select its signing team in `ios/Runner.xcworkspace`, and use a unique `version` and build number in `pubspec.yaml`. Then build and sign:

```sh
flutter build ipa --release --dart-define=API_BASE_URL=https://YOUR_API
```

The archive and IPA are placed under `build/ios/archive` and `build/ios/ipa`. Keep signing certificates and provisioning profiles out of Git. [Flutter's iOS release guide](https://docs.flutter.dev/deployment/ios) covers App Store Connect and TestFlight submission.

## Device QA before release

Use a real iPhone and an iPad or iPad Simulator. Verify activation reports platform `ios`, a second device requires seller unbind, and app minimum-version rules work. Test an offline booking through dispatch, partial return, payment, invoice, backup and sync to another device. Check camera and photo-library prompts in English and Hindi, image selection, PDF share/print, WhatsApp link, staff PIN permissions, and due reminders with notification permission. Reopen offline, then upgrade the app to verify Drift data and pending outbox survive. Review large text and VoiceOver focus on narrow screens.

No Mac, Apple signing account, hosted HTTPS API or iOS device is available in this workspace, so an iOS binary and device QA remain unverified. Record Xcode/Flutter versions, the build identifier, device model, iOS version and any issues when those checks are performed.
