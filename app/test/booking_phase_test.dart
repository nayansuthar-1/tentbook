import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/app_theme.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/bookings/booking_repository.dart';
import 'package:tentbook_app/features/bookings/bookings_screen.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = '00000000-0000-4000-8000-000000000abc';

  test('offline booking lifecycle, validation, and recovery', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final sync = SyncRepository(database, DriftProfileRepository(database));
    final bookings = BookingRepository(database);
    final customer = await sync.saveCustomer(
      shop,
      name: 'Meera',
      phone: '9876543210',
      address: 'Village',
    );
    final draft = BookingDraft(
      customerId: customer,
      eventType: 'wedding',
      startDate: '2027-01-10',
      endDate: '2027-01-12',
      venue: 'Village hall',
    );
    final id = await bookings.save(shop, draft);
    expect((await bookings.pending(shop)).single.booking.status, 'draft');
    final customerOutbox = (await sync.pendingCustomers(
      shop,
    )).single.row.sequence;
    await sync.markConflict(shop, customerOutbox, customer, 1);
    expect(await bookings.pending(shop), isEmpty);
    await sync.keepLocal(shop, customerOutbox);
    expect((await bookings.pending(shop)).single.booking.id, id);
    await expectLater(
      bookings.save(
        shop,
        BookingDraft(
          customerId: customer,
          eventType: 'wedding',
          startDate: '2027-02-30',
          endDate: '2027-03-01',
        ),
      ),
      throwsArgumentError,
    );
    await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-11',
        endDate: '2027-01-13',
        venue: 'New hall',
        status: 'confirmed',
      ),
      id: id,
    );
    expect((await bookings.get(shop, id))!.eventStartDate, '2027-01-11');
    await expectLater(bookings.save(shop, draft, id: id), throwsStateError);
    await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-11',
        endDate: '2027-01-13',
        status: 'cancelled',
        cancellationReason: 'Event postponed',
      ),
      id: id,
    );
    await expectLater(bookings.save(shop, draft, id: id), throwsStateError);
    final backup = await BackupService(database).export(shop);
    final restored = AppDatabase(NativeDatabase.memory());
    addTearDown(restored.close);
    await BackupService(restored).restore(backup, shop);
    expect(
      (await BookingRepository(restored).get(shop, id))!.status,
      'cancelled',
    );
    expect((await BookingRepository(restored).pending(shop)).length, 1);
    await bookings.softDelete(shop, id);
    expect((await bookings.watchBookings(shop).first), isEmpty);
    expect((await bookings.pending(shop)).single.row.operation, 'delete');
  });

  test(
    'booking pull applies a customer and booking on another device',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final sync = SyncRepository(database, DriftProfileRepository(database));
      final now = DateTime.now().toUtc().toIso8601String();
      const customerId = '00000000-0000-4000-8000-000000000aaa';
      const bookingId = '00000000-0000-4000-8000-000000000bbb';
      await sync.applyPage(
        shop,
        [
          {
            'version': 1,
            'entityType': 'customer',
            'id': customerId,
            'data': {
              'name': 'Asha',
              'phone': null,
              'address': null,
              'createdAt': now,
              'updatedAt': now,
              'deletedAt': null,
            },
          },
          {
            'version': 2,
            'entityType': 'booking',
            'id': bookingId,
            'data': {
              'customerId': customerId,
              'venue': 'Town hall',
              'eventType': 'feast',
              'eventStartDate': '2027-02-01',
              'eventEndDate': '2027-02-02',
              'deliveryAt': null,
              'expectedReturnAt': null,
              'status': 'confirmed',
              'cancellationReason': null,
              'notes': null,
              'extraChargesRupees': 0,
              'discountRupees': 0,
              'gstEnabled': false,
              'gstBasisPoints': 0,
              'dueDate': null,
              'createdByStaffId': null,
              'createdAt': now,
              'updatedAt': now,
              'deletedAt': null,
            },
          },
        ],
        2,
        finished: true,
      );
      final booking = await BookingRepository(database).get(shop, bookingId);
      expect(booking!.status, 'confirmed');
      expect(booking.serverVersion, 2);
      final backup = jsonDecode(
        utf8.decode(await BackupService(database).export(shop)),
      );
      expect(backup['schemaVersion'], 10);
    },
  );

  testWidgets('Hindi booking calendar and form fit phone and desktop', (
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
      deviceId: 'booking-test-device',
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
          home: const Scaffold(body: BookingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('नई बुकिंग'), findsOneWidget);
    await tester.tap(find.byTooltip('नई बुकिंग'));
    await tester.pumpAndSettle();
    expect(find.text('ग्राहक का नाम'), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
