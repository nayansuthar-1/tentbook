import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/app_theme.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/bookings/booking_item_repository.dart';
import 'package:tentbook_app/features/bookings/booking_repository.dart';
import 'package:tentbook_app/features/dispatch/dispatch_repository.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/returns/return_repository.dart';
import 'package:tentbook_app/features/returns/return_screen.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = '00000000-0000-4000-8000-000000000abc';

  testWidgets('partial returns reconcile and fit Hindi phone and desktop', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final now = DateTime.utc(2025, 1, 1);
    await database
        .into(database.localShops)
        .insert(
          LocalShopsCompanion.insert(
            id: shop,
            shopId: shop,
            shopName: 'Tent House',
            ownerName: 'Owner',
            phone: '9876543210',
            createdAt: now,
            updatedAt: now,
          ),
        );
    final sync = SyncRepository(database, DriftProfileRepository(database));
    final customer = await sync.saveCustomer(shop, name: 'Meera');
    final bookings = BookingRepository(database);
    final booking = await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-10',
        endDate: '2027-01-12',
      ),
    );
    final items = BookingItemRepository(database);
    final line = await items.saveOneOff(
      shop,
      booking,
      name: 'Table',
      unit: 'piece',
      quantity: 5,
      rateRupees: 100,
      lossChargeRupees: 25,
      pricingMode: 'per_event',
    );
    await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-10',
        endDate: '2027-01-12',
        status: 'confirmed',
      ),
      id: booking,
    );
    final dispatches = DispatchRepository(database);
    await dispatches.dispatch(
      shop,
      booking,
      representative: 'Meera',
      counts: [DispatchCount(line, 4)],
      canWrite: true,
    );
    final returns = ReturnRepository(database, dispatches);
    expect((await returns.balances(shop, booking)).single.remaining, 4);
    await expectLater(
      returns.add(
        shop,
        booking,
        counts: [ReturnCount(line, 1, 0, 0)],
        canWrite: false,
      ),
      throwsStateError,
    );
    await expectLater(
      returns.add(
        shop,
        booking,
        counts: [ReturnCount(line, 1, 2, 0)],
        canWrite: true,
      ),
      throwsArgumentError,
    );
    final first = await returns.add(
      shop,
      booking,
      counts: [ReturnCount(line, 2, 1, 0)],
      canWrite: true,
    );
    expect((await returns.balances(shop, booking)).single.remaining, 2);
    expect((await bookings.get(shop, booking))!.status, 'dispatched');
    final checkedAt = DateTime.now().toUtc();
    final snapshot = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'return-test',
      shopId: shop,
      licenseType: 'lifetime',
      startsAt: checkedAt.subtract(const Duration(days: 1)),
      expiresAt: null,
      graceDays: 7,
      checkedAt: checkedAt,
      lastObservedAt: checkedAt,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          initialLicenseProvider.overrideWithValue(snapshot),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('hi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ReturnScreen(booking: (await bookings.get(shop, booking))!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReturnScreen), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
    expect(returnCharge(ReturnCount(line, 2, 1, 0), 25), 25);
    await expectLater(
      returns.add(
        shop,
        booking,
        counts: [ReturnCount(line, 3, 0, 0)],
        canWrite: true,
      ),
      throwsStateError,
    );
    await expectLater(
      returns.add(
        shop,
        booking,
        counts: [ReturnCount(line, 1, 0, 1, waived: true)],
        canWrite: true,
      ),
      throwsArgumentError,
    );
    final second = await returns.add(
      shop,
      booking,
      counts: [ReturnCount(line, 1, 0, 1, waived: true)],
      notes: 'Goodwill waiver',
      canWrite: true,
    );
    expect((await returns.balances(shop, booking)).single.remaining, 0);
    expect((await bookings.get(shop, booking))!.status, 'returned');
    expect(returnCharge(ReturnCount(line, 1, 0, 1, waived: true), 25), 0);
    expect(
      returnCharge(ReturnCount(line, 1, 0, 1, overrideRupees: 10), 25),
      10,
    );
    expect((await returns.records(shop, booking)).map((r) => r.id), [
      first,
      second,
    ]);
    expect((await returns.lines(shop, first)).single.damagedQuantity, 1);
    expect((await returns.lines(shop, second)).single.chargeWaived, true);
    expect((await returns.pending(shop)).length, 2);
    await expectLater(
      returns.add(
        shop,
        booking,
        counts: [ReturnCount(line, 1, 0, 0)],
        canWrite: true,
      ),
      throwsStateError,
    );

    final backup = await BackupService(database).export(shop);
    final restored = AppDatabase(NativeDatabase.memory());
    addTearDown(restored.close);
    await BackupService(restored).restore(backup, shop);
    final recovered = ReturnRepository(restored, DispatchRepository(restored));
    expect((await recovered.balances(shop, booking)).single.remaining, 0);
    expect((await recovered.records(shop, booking)).length, 2);
    expect((await recovered.pending(shop)).length, 2);

    // A second device can rebuild the immutable return from the pull feed.
    await restored.customStatement('DELETE FROM local_return_lines');
    await restored.customStatement('DELETE FROM local_return_records');
    await restored.customStatement('DELETE FROM sync_outbox');
    final original = (await returns.records(shop, booking)).first;
    final originalLine = (await returns.lines(shop, first)).single;
    await SyncRepository(restored, DriftProfileRepository(restored)).applyPage(
      shop,
      [
        {
          'entityType': 'return',
          'id': first,
          'version': 77,
          'data': {
            'bookingId': booking,
            'staffId': null,
            'staffName': original.staffName,
            'returnedAt': original.returnedAt.toUtc().toIso8601String(),
            'notes': original.notes,
            'createdAt': original.createdAt.toUtc().toIso8601String(),
            'updatedAt': original.updatedAt.toUtc().toIso8601String(),
            'deletedAt': null,
            'lines': [
              {
                'id': originalLine.id,
                'bookingItemId': line,
                'returnedQuantity': 2,
                'damagedQuantity': 1,
                'lostQuantity': 0,
                'chargeOverrideRupees': null,
                'chargeWaived': false,
                'createdAt': originalLine.createdAt.toUtc().toIso8601String(),
                'updatedAt': originalLine.updatedAt.toUtc().toIso8601String(),
                'deletedAt': null,
              },
            ],
          },
        },
      ],
      77,
      finished: true,
    );
    expect((await recovered.records(shop, booking)).single.serverVersion, 77);
    expect((await recovered.balances(shop, booking)).single.remaining, 2);
  });
}
