import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/staff/staff_session.dart';
import 'package:tentbook_app/features/staff/staff_work_repository.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';

class _MemoryCache implements StaffCache {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Gateway extends StaffGateway {
  bool offline = false;
  final worker = const StaffMember(
    id: '00000000-0000-4000-8000-000000000001',
    name: 'Ravi',
    role: 'staff',
    isActive: true,
  );
  final bookingId = '00000000-0000-4000-8000-000000000002';
  final lineId = '00000000-0000-4000-8000-000000000003';
  final pushed = <Map<String, dynamic>>[];

  @override
  Future<List<StaffMember>> list(LicenseSnapshot license) async {
    if (offline) throw DioException(requestOptions: RequestOptions());
    return [worker];
  }

  @override
  Future<(StaffMember, String)> login(
    LicenseSnapshot license,
    String staffId,
    String pin,
  ) async {
    if (offline) throw DioException(requestOptions: RequestOptions());
    if (staffId != worker.id || pin != '123456') {
      throw DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 401),
      );
    }
    return (worker, 'test-token');
  }

  @override
  Future<List<Map<String, dynamic>>> assigned(LicenseSnapshot license) async =>
      [
        {
          'id': bookingId,
          'customerName': 'Customer',
          'venue': 'Hall',
          'eventStartDate': '2026-12-10',
          'eventEndDate': '2026-12-11',
          'status': 'confirmed',
          'dispatch': null,
          'returned': [],
          'lines': [
            {
              'id': lineId,
              'itemId': null,
              'name': 'Chair',
              'unit': 'piece',
              'quantity': 10,
            },
          ],
        },
      ];

  @override
  Future<Map<String, dynamic>> push(
    LicenseSnapshot license,
    Map<String, dynamic> change,
  ) async {
    pushed.add(change);
    return {'id': change['id'], 'status': 'applied', 'version': 5};
  }
}

void main() {
  test('an unverified offline device does not enter owner mode', () async {
    final gateway = _Gateway()..offline = true;
    final container = ProviderContainer(
      overrides: [
        staffGatewayProvider.overrideWithValue(gateway),
        staffCacheProvider.overrideWithValue(_MemoryCache()),
      ],
    );
    addTearDown(container.dispose);
    final now = DateTime.now().toUtc();
    final license = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'device-12345',
      shopId: '00000000-0000-4000-8000-000000000004',
      licenseType: 'lifetime',
      startsAt: DateTime.utc(2025),
      expiresAt: null,
      graceDays: 7,
      checkedAt: now,
      lastObservedAt: now,
    );
    await container.read(staffSessionProvider.notifier).load(license);
    expect(container.read(staffSessionProvider).verified, false);
  });

  test(
    'Drift v9 upgrades to staff task tables without losing shop data',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'tentbook-staff-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/staff.sqlite');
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
      await old.customStatement('DROP TABLE local_staff_tasks');
      await old.customStatement('DROP TABLE local_staff_actions');
      await old.customStatement('PRAGMA user_version = 9');
      await old.close();
      final upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      expect(
        (await upgraded.select(upgraded.localShops).get()).single.shopName,
        'Old Shop',
      );
      expect(await upgraded.select(upgraded.localStaffTasks).get(), isEmpty);
      expect(await upgraded.select(upgraded.localStaffActions).get(), isEmpty);
    },
  );

  test(
    'staff PIN works offline and assigned dispatch stays queued until sync',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      addTearDown(() => StaffAuth.token = null);
      final gateway = _Gateway();
      final cache = _MemoryCache();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          staffGatewayProvider.overrideWithValue(gateway),
          staffCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(container.dispose);
      final now = DateTime.now().toUtc();
      final license = LicenseSnapshot(
        licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
        phone: '9876543210',
        deviceId: 'device-12345',
        shopId: '00000000-0000-4000-8000-000000000004',
        licenseType: 'lifetime',
        startsAt: DateTime.utc(2025),
        expiresAt: null,
        graceDays: 7,
        checkedAt: now,
        lastObservedAt: now,
      );
      final session = container.read(staffSessionProvider.notifier);
      await session.load(license);
      expect(await session.login(license, gateway.worker, '123456'), true);
      session.logout();
      gateway.offline = true;
      expect(await session.login(license, gateway.worker, '000000'), false);
      expect(await session.login(license, gateway.worker, '123456'), true);
      expect(StaffAuth.token, isNull);

      final work = container.read(staffWorkProvider);
      await work.refresh(license, gateway.worker.id);
      final task =
          (await work.watch(license.shopId, gateway.worker.id).first).single;
      expect(task.snapshotJson.contains('rateRupees'), false);
      await work.addAction(license.shopId, gateway.worker.id, 'dispatch', {
        'bookingId': gateway.bookingId,
        'staffName': 'Ravi',
        'customerRepresentative': 'Client',
        'proofImagePath': null,
        'dispatchedAt': now.toIso8601String(),
        'lines': [
          {
            'id': '00000000-0000-4000-8000-000000000005',
            'bookingItemId': gateway.lineId,
            'quantity': 10,
          },
        ],
      });
      expect(
        (await database.select(database.syncOutbox).get()).single.entityType,
        'staff_dispatch',
      );
      expect(
        jsonDecode(
          (await database.select(database.localStaffTasks).get())
              .single
              .snapshotJson,
        )['status'],
        'dispatched',
      );
      await work.flush(license, gateway.worker.id);
      expect(gateway.pushed, isEmpty);
      StaffAuth.token = 'test-token';
      await work.flush(license, gateway.worker.id);
      expect(gateway.pushed.single['entityType'], 'dispatch');
      expect(await database.select(database.syncOutbox).get(), isEmpty);
      expect(
        (await database.select(database.localStaffActions).get())
            .single
            .syncedAt,
        isNotNull,
      );
      final backup = await BackupService(database).export(license.shopId);
      final copy = AppDatabase(NativeDatabase.memory());
      addTearDown(copy.close);
      await BackupService(copy).restore(backup, license.shopId);
      expect((await copy.select(copy.localStaffTasks).get()).length, 1);
      final legacy = jsonDecode(utf8.decode(backup)) as Map<String, dynamic>;
      legacy['schemaVersion'] = 9;
      (legacy['tables'] as Map<String, dynamic>).remove('local_staff_tasks');
      (legacy['tables'] as Map<String, dynamic>).remove('local_staff_actions');
      await BackupService(copy).restore(
        Uint8List.fromList(utf8.encode(jsonEncode(legacy))),
        license.shopId,
      );
      expect(await copy.select(copy.localStaffTasks).get(), isEmpty);
      await session.pinChanged(license);
      expect(await session.login(license, gateway.worker, '123456'), false);
    },
  );
}
