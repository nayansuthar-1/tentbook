import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/app_theme.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/bookings/booking_item_repository.dart';
import 'package:tentbook_app/features/bookings/booking_items_screen.dart';
import 'package:tentbook_app/features/bookings/booking_repository.dart';
import 'package:tentbook_app/features/items/catalog_repository.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = '00000000-0000-4000-8000-000000000abc';

  test(
    'inclusive overlap reserves only confirmed and dispatched stock',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final bookings = BookingRepository(database);
      final lines = BookingItemRepository(database);
      final catalog = CatalogRepository(database);
      final customer = await SyncRepository(
        database,
        DriftProfileRepository(database),
      ).saveCustomer(shop, name: 'Meera');
      final item = await catalog.save(
        shop,
        name: 'Tent',
        unit: 'piece',
        stockQuantity: 10,
        pricingMode: 'per_day',
        rateRupees: 100,
        lossChargeRupees: 50,
      );

      Future<String> booking(String start, String end) => bookings.save(
        shop,
        BookingDraft(
          customerId: customer,
          eventType: 'wedding',
          startDate: start,
          endDate: end,
        ),
      );
      Future<String> confirm(String id, String start, String end) =>
          bookings.save(
            shop,
            BookingDraft(
              customerId: customer,
              eventType: 'wedding',
              startDate: start,
              endDate: end,
              status: 'confirmed',
            ),
            id: id,
          );
      Future<int> available(
        String start,
        String end, {
        String? exclude,
      }) async => (await lines
          .watchAvailability(shop, start, end, excludingBookingId: exclude)
          .first)[item]!;

      final first = await booking('2027-01-10', '2027-01-12');
      final lineId = await lines.saveCatalog(shop, first, item, 6);
      expect(await available('2027-01-12', '2027-01-13'), 10);
      await confirm(first, '2027-01-10', '2027-01-12');
      expect(await available('2027-01-12', '2027-01-13'), 4);
      await (database.update(database.localBookings)
            ..where((t) => t.id.equals(first)))
          .write(const LocalBookingsCompanion(status: Value('dispatched')));
      expect(await available('2027-01-12', '2027-01-13'), 4);
      await (database.update(database.localBookings)
            ..where((t) => t.id.equals(first)))
          .write(const LocalBookingsCompanion(status: Value('confirmed')));
      expect(await available('2027-01-13', '2027-01-14'), 10);
      expect(await available('2027-01-12', '2027-01-13', exclude: first), 10);

      final second = await booking('2027-01-12', '2027-01-14');
      await lines.saveCatalog(shop, second, item, 5);
      expect((await lines.shortages(shop, second)).single.shortBy, 1);
      await lines.saveCatalog(shop, second, item, 4);
      expect(await lines.shortages(shop, second), isEmpty);
      await confirm(second, '2027-01-12', '2027-01-14');
      expect(await available('2027-01-12', '2027-01-12'), 0);
      expect(
        (await lines.shortagesForDates(
          shop,
          second,
          '2027-01-11',
          '2027-01-12',
        )),
        isEmpty,
      );

      await catalog.save(
        shop,
        id: item,
        name: 'Tent',
        unit: 'piece',
        stockQuantity: 10,
        pricingMode: 'per_day',
        rateRupees: 250,
        lossChargeRupees: 90,
      );
      await lines.saveCatalog(shop, first, item, 6);
      final frozen = (await lines.watchLines(shop, first).first).single;
      expect(frozen.id, lineId);
      expect(frozen.rateRupees, 100);
      expect(frozen.lossChargeRupees, 50);
      expect(
        BookingItemRepository.amount(frozen, '2027-01-10', '2027-01-12'),
        1800,
      );

      await bookings.save(
        shop,
        BookingDraft(
          customerId: customer,
          eventType: 'wedding',
          startDate: '2027-01-12',
          endDate: '2027-01-14',
          status: 'cancelled',
          cancellationReason: 'Cancelled',
        ),
        id: second,
      );
      expect(await available('2027-01-12', '2027-01-12'), 4);
      await lines.remove(shop, lineId);
      expect(await available('2027-01-12', '2027-01-12'), 10);
    },
  );

  test('one-off amount and deletion queue', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final sync = SyncRepository(database, DriftProfileRepository(database));
    final customer = await sync.saveCustomer(shop, name: 'Asha');
    final bookings = BookingRepository(database);
    final booking = await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'feast',
        startDate: '2027-02-01',
        endDate: '2027-02-03',
      ),
    );
    final lines = BookingItemRepository(database);
    final lineId = await lines.saveOneOff(
      shop,
      booking,
      name: 'Special table',
      unit: 'piece',
      quantity: 2,
      rateRupees: 300,
      pricingMode: 'per_event',
    );
    final line = (await lines.watchLines(shop, booking).first).single;
    expect(BookingItemRepository.amount(line, '2027-02-01', '2027-02-03'), 600);
    expect((await lines.pending(shop)).single.row.operation, 'upsert');
    final backup = await BackupService(database).export(shop);
    final restored = AppDatabase(NativeDatabase.memory());
    addTearDown(restored.close);
    await BackupService(restored).restore(backup, shop);
    expect(
      (await BookingItemRepository(restored).get(shop, lineId))!.quantity,
      2,
    );
    expect(
      (await BookingItemRepository(
        restored,
      ).pending(shop)).single.row.operation,
      'upsert',
    );
    await bookings.softDelete(shop, booking);
    expect(await lines.watchLines(shop, booking).first, isEmpty);
    expect((await lines.pending(shop)).single.row.operation, 'delete');
    expect((await lines.get(shop, lineId))!.deletedAt, isNotNull);
  });

  testWidgets('item picker fits phone and desktop in Hindi', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final customer = await SyncRepository(
      database,
      DriftProfileRepository(database),
    ).saveCustomer(shop, name: 'Meera');
    final bookings = BookingRepository(database);
    final id = await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-03-10',
        endDate: '2027-03-12',
      ),
    );
    final now = DateTime.now().toUtc();
    final snapshot = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'booking-item-test',
      shopId: shop,
      licenseType: 'lifetime',
      startsAt: now.subtract(const Duration(days: 1)),
      expiresAt: null,
      graceDays: 7,
      checkedAt: now,
      lastObservedAt: now,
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
          home: BookingItemsScreen(booking: (await bookings.get(shop, id))!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
