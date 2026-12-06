import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:tentbook_app/core/widgets/tent_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/core/localization/locale_controller.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/business_profile.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/profile/profile_screen.dart';
import 'package:tentbook_app/features/sync/sync_controller.dart';
import 'package:tentbook_app/features/staff/staff_session.dart';
import 'package:tentbook_app/main.dart';

class _Store implements ActivationStore {
  LicenseSnapshot? snapshot;
  @override
  Future<LicenseSnapshot?> readSnapshot() async => snapshot;
  @override
  Future<void> writeSnapshot(LicenseSnapshot value) async => snapshot = value;
  @override
  Future<String> getOrCreateDeviceId() async => 'device-phase-six';
}

class _ProfileStore implements ProfileRepository {
  BusinessProfile? profile;
  PendingProfile? pending;
  @override
  Future<BusinessProfile?> load(String shopId) async => profile;
  @override
  Future<void> seedFromServer(BusinessProfile value) async {
    if (pending == null) profile = value;
  }

  @override
  Future<void> saveDraft(BusinessProfile value) async {
    profile = value;
    pending = PendingProfile(value, 1);
  }

  @override
  Future<PendingProfile?> pendingDraft(String shopId) async => pending;
  @override
  Future<bool> hasPending(String shopId) async => pending != null;
  @override
  Future<void> markSynced(String shopId, int sequence) async => pending = null;
}

class _Gateway implements LicenseGateway {
  _Gateway(this.verification);
  LicenseVerification verification;
  bool offline = false;
  bool requireProfilePhone = false;
  @override
  Future<LicenseVerification> activate(
    String key,
    String phone,
    String deviceId,
  ) async => verification;
  @override
  Future<LicenseVerification> check(LicenseSnapshot snapshot) async {
    if (offline) throw LicenseNetworkException();
    if (requireProfilePhone && snapshot.phone != verification.profile?.phone) {
      return const LicenseVerification(valid: false, reason: 'phone_mismatch');
    }
    return verification;
  }

  @override
  Future<BusinessProfile> updateProfile(
    LicenseSnapshot snapshot,
    BusinessProfile profile,
  ) async => profile;
}

class _LocaleStore implements LocaleStore {
  @override
  Future<String?> readCode() async => 'en';
  @override
  Future<void> writeCode(String code) async {}
}

class _SyncGateway implements SyncGateway {
  @override
  Future<BusinessProfile> uploadLogo(
    String key,
    String deviceId,
    String? logoData,
  ) async => throw UnimplementedError();
  @override
  Future<List<Map<String, dynamic>>> push(
    String key,
    String deviceId,
    List<Map<String, dynamic>> changes,
  ) async => [];
  @override
  Future<Map<String, dynamic>> pull(
    String key,
    String deviceId,
    int cursor,
  ) async => {
    'changes': <Map<String, dynamic>>[],
    'nextCursor': cursor,
    'hasMore': false,
  };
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
  final start = DateTime.utc(2026, 12, 4, 10);
  final profile = BusinessProfile(
    id: 'shop-1',
    shopName: 'Amber Tents',
    ownerName: 'Asha',
    phone: '9876543210',
    createdAt: start,
    updatedAt: start,
  );

  test(
    'activation, offline grace, expiry and revocation preserve read access',
    () async {
      var now = start;
      final store = _Store();
      final profiles = _ProfileStore();
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final gateway = _Gateway(
        LicenseVerification(
          valid: true,
          shopId: 'shop-1',
          licenseType: 'subscription',
          startsAt: start.subtract(const Duration(days: 1)),
          expiresAt: start.add(const Duration(days: 10)),
          graceDays: 2,
          checkedAt: start,
          profile: profile,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          activationStoreProvider.overrideWithValue(store),
          licenseGatewayProvider.overrideWithValue(gateway),
          staffGatewayProvider.overrideWithValue(_EmptyStaffGateway()),
          staffCacheProvider.overrideWithValue(_MemoryStaffCache()),
          profileRepositoryProvider.overrideWithValue(profiles),
          appDatabaseProvider.overrideWithValue(database),
          syncGatewayProvider.overrideWithValue(_SyncGateway()),
          licenseClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(licenseControllerProvider.notifier);
      expect(
        container.read(licenseControllerProvider).accessAt(now),
        LicenseAccess.needsActivation,
      );
      expect(
        await controller.activate(
          'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
          '9876543210',
        ),
        true,
      );
      expect(store.snapshot?.deviceId, 'device-phase-six');
      expect(profiles.profile?.shopName, 'Amber Tents');
      expect(
        container.read(licenseControllerProvider).accessAt(now),
        LicenseAccess.active,
      );

      gateway.offline = true;
      now = now.add(const Duration(days: 1));
      await controller.refresh();
      expect(
        container.read(licenseControllerProvider).accessAt(now),
        LicenseAccess.offlineGrace,
      );
      now = start.add(const Duration(days: 3));
      await controller.refresh();
      expect(
        container.read(licenseControllerProvider).accessAt(now),
        LicenseAccess.readOnly,
      );
      expect(
        container.read(licenseControllerProvider).reasonAt(now),
        'offline_grace_ended',
      );
      expect(profiles.profile?.shopName, 'Amber Tents');

      gateway.offline = false;
      gateway.verification = LicenseVerification(
        valid: false,
        reason: 'revoked',
        shopId: 'shop-1',
        licenseType: 'subscription',
        graceDays: 2,
      );
      await controller.refresh();
      expect(store.snapshot?.denialReason, 'revoked');
      expect(
        container.read(licenseControllerProvider).accessAt(now),
        LicenseAccess.readOnly,
      );
      expect(profiles.profile?.shopName, 'Amber Tents');
    },
  );

  test('license state blocks writes after expiry or clock rollback', () {
    final snapshot = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'device-phase-six',
      shopId: 'shop-1',
      licenseType: 'subscription',
      startsAt: start.subtract(const Duration(days: 1)),
      expiresAt: start.add(const Duration(days: 1)),
      graceDays: 7,
      checkedAt: start,
      lastObservedAt: start,
    );
    expect(LicenseState(snapshot: snapshot).canWriteAt(start), true);
    expect(
      LicenseState(
        snapshot: snapshot,
      ).reasonAt(start.add(const Duration(days: 2))),
      'expired',
    );
    expect(
      LicenseState(
        snapshot: snapshot,
      ).reasonAt(start.subtract(const Duration(hours: 1))),
      'clock_changed',
    );
  });

  test(
    'check recovers after profile phone changed before snapshot was saved',
    () async {
      final store = _Store();
      final profiles = _ProfileStore()
        ..profile = BusinessProfile(
          id: 'shop-1',
          shopName: 'Amber Tents',
          ownerName: 'Asha',
          phone: '9999999999',
          createdAt: start,
          updatedAt: start,
        );
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final gateway = _Gateway(
        LicenseVerification(
          valid: true,
          shopId: 'shop-1',
          licenseType: 'lifetime',
          startsAt: start.subtract(const Duration(days: 1)),
          graceDays: 7,
          checkedAt: start,
          profile: profiles.profile,
        ),
      )..requireProfilePhone = true;
      final old = LicenseSnapshot(
        licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
        phone: '9876543210',
        deviceId: 'device-phase-six',
        shopId: 'shop-1',
        licenseType: 'lifetime',
        startsAt: start.subtract(const Duration(days: 1)),
        expiresAt: null,
        graceDays: 7,
        checkedAt: start,
        lastObservedAt: start,
      );
      final container = ProviderContainer(
        overrides: [
          initialLicenseProvider.overrideWithValue(old),
          activationStoreProvider.overrideWithValue(store),
          licenseGatewayProvider.overrideWithValue(gateway),
          staffGatewayProvider.overrideWithValue(_EmptyStaffGateway()),
          staffCacheProvider.overrideWithValue(_MemoryStaffCache()),
          profileRepositoryProvider.overrideWithValue(profiles),
          appDatabaseProvider.overrideWithValue(database),
          syncGatewayProvider.overrideWithValue(_SyncGateway()),
          licenseClockProvider.overrideWithValue(() => start),
        ],
      );
      addTearDown(container.dispose);
      await container.read(licenseControllerProvider.notifier).refresh();
      expect(store.snapshot?.phone, '9999999999');
      expect(
        container.read(licenseControllerProvider).accessAt(start),
        LicenseAccess.active,
      );
    },
  );

  test(
    'profile edits remain local and queued, and server refresh preserves the logo',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftProfileRepository(database);
      await repository.seedFromServer(profile);
      expect((await repository.load('shop-1'))?.shopName, 'Amber Tents');
      final changed = BusinessProfile(
        id: 'shop-1',
        shopName: 'New Shop',
        ownerName: 'Asha',
        phone: '9999999999',
        logoPath: 'data:image/jpeg;base64,AA==',
        createdAt: start,
        updatedAt: start.add(const Duration(minutes: 1)),
      );
      await repository.saveDraft(changed);
      final pending = await repository.pendingDraft('shop-1');
      expect(pending?.profile.shopName, 'New Shop');
      expect(await repository.hasPending('shop-1'), true);
      await repository.seedFromServer(profile);
      expect((await repository.load('shop-1'))?.shopName, 'New Shop');
      await repository.markSynced('shop-1', pending!.sequence);
      expect(await repository.pendingDraft('shop-1'), isNull);
      expect(
        await repository.hasPending('shop-1'),
        true,
      ); // logo awaits image sync
      await repository.seedFromServer(profile);
      expect((await repository.load('shop-1'))?.logoPath, changed.logoPath);
    },
  );

  testWidgets('first launch activates and revoked profile stays readable', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final now = DateTime.now().toUtc();
    final store = _Store();
    final profiles = _ProfileStore();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final gateway = _Gateway(
      LicenseVerification(
        valid: true,
        shopId: 'shop-1',
        licenseType: 'lifetime',
        startsAt: now.subtract(const Duration(days: 1)),
        graceDays: 7,
        checkedAt: now,
        profile: BusinessProfile(
          id: 'shop-1',
          shopName: 'Amber Tents',
          ownerName: 'Asha',
          phone: '9876543210',
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
    final container = ProviderContainer(
      overrides: [
        activationStoreProvider.overrideWithValue(store),
        licenseGatewayProvider.overrideWithValue(gateway),
        staffGatewayProvider.overrideWithValue(_EmptyStaffGateway()),
        staffCacheProvider.overrideWithValue(_MemoryStaffCache()),
        profileRepositoryProvider.overrideWithValue(profiles),
        appDatabaseProvider.overrideWithValue(database),
        syncGatewayProvider.overrideWithValue(_SyncGateway()),
        localeStoreProvider.overrideWithValue(_LocaleStore()),
        initialLanguageProvider.overrideWithValue('en'),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TentBookApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Set up TentBook'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '9876543210');
    await tester.tap(find.text('Activate'));
    await tester.pumpAndSettle();
    expect(find.byType(TentBottomNavigation), findsOneWidget);
    await tester.tap(find.text('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Business profile').first);
    await tester.pumpAndSettle();
    expect(find.text('Amber Tents'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Shop name'),
      'New Shop',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save profile'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('Save profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(profiles.profile?.shopName, 'New Shop');

    gateway.verification = const LicenseVerification(
      valid: false,
      reason: 'revoked',
    );
    await container.read(licenseControllerProvider.notifier).refresh();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(find.text('Read-only mode'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.widgetWithText(TextFormField, 'Shop name'),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
    await tester.scrollUntilVisible(
      find.text('Copy profile details'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(ProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save profile'), findsNothing);
    expect(find.text('Copy profile details'), findsOneWidget);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 1100));
    await tester.pumpAndSettle();
    expect(find.text('Read-only mode'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
