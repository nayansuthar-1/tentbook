import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/core/widgets/tent_widgets.dart';
import 'package:tentbook_app/core/localization/locale_controller.dart';
import 'package:tentbook_app/core/platform/app_platform.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/business_profile.dart';
import 'package:tentbook_app/features/staff/staff_session.dart';
import 'package:tentbook_app/main.dart';

class _MemoryLocaleStore implements LocaleStore {
  String? code;

  @override
  Future<String?> readCode() async => code;

  @override
  Future<void> writeCode(String code) async => this.code = code;
}

class _MemoryActivationStore implements ActivationStore {
  _MemoryActivationStore(this.snapshot);
  LicenseSnapshot? snapshot;

  @override
  Future<LicenseSnapshot?> readSnapshot() async => snapshot;
  @override
  Future<void> writeSnapshot(LicenseSnapshot value) async => snapshot = value;
  @override
  Future<String> getOrCreateDeviceId() async => 'test-device-123';
}

class _OfflineGateway implements LicenseGateway {
  @override
  Future<LicenseVerification> activate(
    String key,
    String phone,
    String deviceId,
  ) async => throw LicenseNetworkException();
  @override
  Future<LicenseVerification> check(LicenseSnapshot snapshot) async =>
      throw LicenseNetworkException();
  @override
  Future<BusinessProfile> updateProfile(
    LicenseSnapshot snapshot,
    BusinessProfile profile,
  ) async => throw LicenseNetworkException();
}

class _EmptyStaffGateway extends StaffGateway {
  @override
  Future<List<StaffMember>> list(LicenseSnapshot license) async => [];
}

class _MemoryStaffCache implements StaffCache {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test('native API metadata distinguishes iOS from Android', () {
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(AppPlatform.apiName, 'ios');
      expect(AppPlatform.deviceLabel, 'iPhone or iPad');
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(AppPlatform.apiName, 'android');
      expect(AppPlatform.deviceLabel, 'Android device');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('local schema opens and creates catalog table', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(await database.select(database.localItems).get(), isEmpty);
  });

  test(
    'language preference falls back to English and persists Hindi',
    () async {
      final store = _MemoryLocaleStore()..code = 'unsupported';
      expect(await loadInitialLanguage(store), 'en');
      await store.writeCode('hi');
      expect(await loadInitialLanguage(store), 'hi');
    },
  );

  testWidgets('bilingual shell fits phone and desktop', (tester) async {
    final store = _MemoryLocaleStore();
    final now = DateTime.now().toUtc();
    final activation = _MemoryActivationStore(
      LicenseSnapshot(
        licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
        phone: '9876543210',
        deviceId: 'test-device-123',
        shopId: 'shop-1',
        licenseType: 'lifetime',
        startsAt: DateTime.utc(2025),
        expiresAt: null,
        graceDays: 7,
        checkedAt: now,
        lastObservedAt: now,
      ),
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localeStoreProvider.overrideWithValue(store),
          initialLanguageProvider.overrideWithValue('en'),
          activationStoreProvider.overrideWithValue(activation),
          initialLicenseProvider.overrideWithValue(activation.snapshot),
          licenseGatewayProvider.overrideWithValue(_OfflineGateway()),
          staffGatewayProvider.overrideWithValue(_EmptyStaffGateway()),
          staffCacheProvider.overrideWithValue(_MemoryStaffCache()),
        ],
        child: const TentBookApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TentBottomNavigation), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी').first);
    await tester.pumpAndSettle();
    expect(store.code, 'hi');
    expect(find.text('होम'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('होम').first);
    await tester.pumpAndSettle();
    expect(find.text('आज भेजना है'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('और').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('लाइसेंस चालू करें'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('लाइसेंस चालू करें').first);
    await tester.pumpAndSettle();
    expect(find.text('दूसरा लाइसेंस उपयोग करें'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.tap(find.text('होम').first);
    await tester.pumpAndSettle();
    expect(find.text('आज भेजना है'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(390, 844);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await tester.pumpAndSettle();
    expect(find.byType(TentBottomNavigation), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
