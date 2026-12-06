import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/profile/business_profile.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_controller.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';
import 'package:tentbook_app/features/sync/sync_screen.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';

class _Gateway implements SyncGateway {
  final changes = <Map<String, dynamic>>[];
  bool offline = false;
  int version = 0;
  BusinessProfile? profile;

  @override
  Future<BusinessProfile> uploadLogo(
    String key,
    String deviceId,
    String? logoData,
  ) async {
    if (offline) throw StateError('offline');
    profile = BusinessProfile(
      id: profile!.id,
      shopName: profile!.shopName,
      ownerName: profile!.ownerName,
      phone: profile!.phone,
      logoPath: logoData,
      createdAt: profile!.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
    return profile!;
  }

  @override
  Future<List<Map<String, dynamic>>> push(
    String key,
    String deviceId,
    List<Map<String, dynamic>> input,
  ) async {
    if (offline) throw StateError('offline');
    final results = <Map<String, dynamic>>[];
    for (final row in input) {
      final id = row['id'] as String;
      final current = changes.where((item) => item['id'] == id).lastOrNull;
      final currentVersion = current?['version'] as int? ?? 0;
      if (row['baseVersion'] != currentVersion) {
        results.add({
          'id': id,
          'status': 'conflict',
          'version': currentVersion,
          'serverRecord': current?['data'],
        });
        continue;
      }
      version++;
      final now = DateTime.now().toUtc().toIso8601String();
      final data = row['data'] as Map<String, dynamic>?;
      changes.add({
        'version': version,
        'entityType': 'customer',
        'id': id,
        'data': {
          'id': id,
          'name': data?['name'] ?? current?['data']['name'],
          'phone': data?['phone'] ?? current?['data']['phone'],
          'address': data?['address'] ?? current?['data']['address'],
          'createdAt': current?['data']['createdAt'] ?? now,
          'updatedAt': now,
          'deletedAt': row['operation'] == 'delete' ? now : null,
        },
      });
      results.add({'id': id, 'status': 'applied', 'version': version});
    }
    return results;
  }

  @override
  Future<Map<String, dynamic>> pull(
    String key,
    String deviceId,
    int cursor,
  ) async {
    if (offline) throw StateError('offline');
    final newer = changes
        .where((item) => (item['version'] as int) > cursor)
        .toList();
    return {
      'changes': newer,
      'nextCursor': newer.isEmpty ? cursor : newer.last['version'],
      'hasMore': false,
    };
  }
}

ProviderContainer _container(AppDatabase database, _Gateway gateway) =>
    ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        profileRepositoryProvider.overrideWithValue(
          DriftProfileRepository(database),
        ),
        syncGatewayProvider.overrideWithValue(gateway),
      ],
    );

void main() {
  testWidgets('sync and backup stays usable at phone and desktop widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final now = DateTime.now().toUtc();
    final snapshot = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'device-phase-seven',
      shopId: 'shop-1',
      licenseType: 'subscription',
      startsAt: now.subtract(const Duration(days: 2)),
      expiresAt: now.subtract(const Duration(days: 1)),
      graceDays: 7,
      checkedAt: now,
      lastObservedAt: now,
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        profileRepositoryProvider.overrideWithValue(
          DriftProfileRepository(database),
        ),
        initialLicenseProvider.overrideWithValue(snapshot),
        syncGatewayProvider.overrideWithValue(_Gateway()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: UncontrolledProviderScope(
          container: container,
          child: const SyncScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sync and backup'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Export backup'), 200);
    final export = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Export backup'),
    );
    final restore = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Restore backup'),
    );
    expect(export.onPressed, isNotNull);
    expect(restore.onPressed, isNull);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('existing local database upgrades without losing shop data', () async {
    final directory = await Directory.systemTemp.createTemp(
      'tentbook-migration-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/app.sqlite');
    final old = AppDatabase(NativeDatabase(file));
    final now = DateTime.now().toUtc();
    await old
        .into(old.localShops)
        .insert(
          LocalShopsCompanion.insert(
            id: 'shop-1',
            shopId: 'shop-1',
            shopName: 'Old Shop',
            ownerName: 'Owner',
            phone: '9876543210',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await old.customStatement(
      'ALTER TABLE local_shops DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_customers DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_items DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_bookings DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_booking_items DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_dispatch_records DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_dispatch_records DROP COLUMN staff_name',
    );
    await old.customStatement(
      'ALTER TABLE local_return_records DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_return_records DROP COLUMN staff_name',
    );
    await old.customStatement(
      'ALTER TABLE local_payments DROP COLUMN server_version',
    );
    await old.customStatement(
      'ALTER TABLE local_invoices DROP COLUMN server_version',
    );
    await old.customStatement('DROP TABLE sync_states');
    await old.customStatement('PRAGMA user_version = 1');
    await old.close();
    final upgraded = AppDatabase(NativeDatabase(file));
    addTearDown(upgraded.close);
    final shops = await upgraded.select(upgraded.localShops).get();
    expect(shops.single.shopName, 'Old Shop');
    expect(shops.single.serverVersion, 0);
    expect(await upgraded.select(upgraded.syncStates).get(), isEmpty);
  });

  test(
    'offline customer outbox syncs to another device and keeps tombstones',
    () async {
      final gateway = _Gateway()..offline = true;
      final dbA = AppDatabase(NativeDatabase.memory());
      final dbB = AppDatabase(NativeDatabase.memory());
      addTearDown(dbA.close);
      addTearDown(dbB.close);
      final a = _container(dbA, gateway);
      final b = _container(dbB, gateway);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final aRepo = a.read(syncRepositoryProvider);
      final bRepo = b.read(syncRepositoryProvider);
      const shop = 'shop-1';
      final id = await aRepo.saveCustomer(shop, name: 'Asha');
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      expect((await aRepo.counts(shop)).pending, 1);
      gateway.offline = false;
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-b');
      expect((await bRepo.customer(shop, id))?.name, 'Asha');
      expect((await aRepo.counts(shop)).pending, 0);

      await bRepo.saveCustomer(shop, id: id, name: 'Changed on B');
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-b');
      await aRepo.saveCustomer(shop, id: id, name: 'Changed offline on A');
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      expect((await aRepo.counts(shop)).conflicts, 1);
      expect((await aRepo.customer(shop, id))?.name, 'Changed offline on A');
      final conflict = (await aRepo.conflicts(shop)).single;
      await aRepo.keepLocal(shop, conflict.row.sequence);
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-b');
      expect((await bRepo.customer(shop, id))?.name, 'Changed offline on A');

      await aRepo.saveCustomer(shop, id: id, name: 'Unsynced on A');
      await bRepo.saveCustomer(shop, id: id, name: 'Latest on B');
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-b');
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      final secondConflict = (await aRepo.conflicts(shop)).single;
      await aRepo.useServer(shop, secondConflict.row.sequence);
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      expect((await aRepo.customer(shop, id))?.name, 'Latest on B');

      await aRepo.deleteCustomer(shop, id);
      await a
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-a');
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'device-b');
      expect((await bRepo.customer(shop, id))?.deletedAt, isNotNull);
    },
  );

  test(
    'backup restores a profile, unsent customer edit and cursor for same shop',
    () async {
      final source = AppDatabase(NativeDatabase.memory());
      final target = AppDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      addTearDown(target.close);
      final gateway = _Gateway()..version = 42;
      final a = _container(source, gateway);
      final b = _container(target, gateway);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      const shop = 'shop-1';
      final now = DateTime.now().toUtc();
      await a
          .read(profileRepositoryProvider)
          .seedFromServer(
            BusinessProfile(
              id: shop,
              shopName: 'Amber Tents',
              ownerName: 'Asha',
              phone: '9876543210',
              createdAt: now,
              updatedAt: now,
            ),
          );
      final id = await a
          .read(syncRepositoryProvider)
          .saveCustomer(shop, name: 'Local customer');
      await a
          .read(syncRepositoryProvider)
          .applyPage(shop, [], 42, finished: true);
      await source
          .into(source.localItems)
          .insert(
            LocalItemsCompanion.insert(
              id: 'item-1',
              shopId: shop,
              name: 'Stored chair',
              unit: 'piece',
              stockQuantity: 12,
              pricingMode: 'per_event',
              rateRupees: 10,
              lossChargeRupees: 50,
              createdAt: now,
              updatedAt: now,
            ),
          );
      final bytes = await BackupService(source).export(shop);
      expect(
        BackupService(source).preview(bytes, shop).recordCount,
        greaterThan(1),
      );
      expect(
        () => BackupService(target).preview(bytes, 'another-shop'),
        throwsFormatException,
      );
      await BackupService(target).restore(bytes, shop);
      final legacy = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      legacy['schemaVersion'] = 2;
      (legacy['tables'] as Map<String, dynamic>).remove('local_staff_tasks');
      (legacy['tables'] as Map<String, dynamic>).remove('local_staff_actions');
      for (final row
          in (legacy['tables'] as Map<String, dynamic>)['local_items']
              as List) {
        (row as Map<String, dynamic>).remove('server_version');
      }
      await BackupService(
        target,
      ).restore(Uint8List.fromList(utf8.encode(jsonEncode(legacy))), shop);
      expect(
        (await target.select(target.localItems).get()).single.serverVersion,
        0,
      );
      expect(
        (await b.read(profileRepositoryProvider).load(shop))?.shopName,
        'Amber Tents',
      );
      expect(
        (await b.read(syncRepositoryProvider).customer(shop, id))?.name,
        'Local customer',
      );
      expect((await b.read(syncRepositoryProvider).counts(shop)).pending, 1);
      expect(await b.read(syncRepositoryProvider).cursor(shop), 42);
      await b
          .read(syncControllerProvider.notifier)
          .run(shopId: shop, key: 'key', deviceId: 'restored-device');
      expect((await b.read(syncRepositoryProvider).counts(shop)).pending, 0);

      await target.customStatement(
        'UPDATE local_shops SET shop_name = ? WHERE id = ?',
        ['Keep Me', shop],
      );
      final broken = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final tables = broken['tables'] as Map<String, dynamic>;
      (tables['local_customers'] as List).first['unknown_column'] = 'bad';
      final brokenBytes = Uint8List.fromList(utf8.encode(jsonEncode(broken)));
      await expectLater(
        BackupService(target).restore(brokenBytes, shop),
        throwsFormatException,
      );
      expect(
        (await b.read(profileRepositoryProvider).load(shop))?.shopName,
        'Keep Me',
      );
    },
  );
}
