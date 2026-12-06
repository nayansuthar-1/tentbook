import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/app_theme.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/finance/finance_repository.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/reports/report_document.dart';
import 'package:tentbook_app/features/reports/report_repository.dart';
import 'package:tentbook_app/features/reports/reports_screen.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';
import 'package:tentbook_app/l10n/generated/app_localizations_en.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = 'shop-one';
  const other = 'shop-two';
  final now = DateTime.utc(2026, 12, 15, 12);

  test(
    'reports reconcile with booking statements, cash and movement records',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> customer(String tenant, String id, String name) async {
        await db
            .into(db.localCustomers)
            .insert(
              LocalCustomersCompanion.insert(
                id: id,
                shopId: tenant,
                name: name,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      Future<void> booking(
        String tenant,
        String id,
        String customerId,
        String date, {
        int extras = 0,
        int discount = 0,
        bool gst = false,
        int rate = 0,
        String status = 'confirmed',
      }) async {
        await db
            .into(db.localBookings)
            .insert(
              LocalBookingsCompanion.insert(
                id: id,
                shopId: tenant,
                customerId: customerId,
                eventType: 'wedding',
                eventStartDate: date,
                eventEndDate: date == '2026-12-10' ? '2026-12-11' : date,
                status: status,
                extraChargesRupees: Value(extras),
                discountRupees: Value(discount),
                gstEnabled: Value(gst),
                gstBasisPoints: Value(rate),
                dueDate: const Value('2026-12-12'),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      Future<void> payment(
        String tenant,
        String id,
        String bookingId,
        int amount,
        DateTime paidAt,
      ) async {
        await db
            .into(db.localPayments)
            .insert(
              LocalPaymentsCompanion.insert(
                id: id,
                shopId: tenant,
                bookingId: bookingId,
                kind: 'advance',
                amountRupees: amount,
                mode: 'upi',
                paidAt: paidAt,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      await customer(shop, 'customer-a', 'Meera');
      await customer(other, 'customer-b', 'Other shop');
      await booking(
        shop,
        'booking-a',
        'customer-a',
        '2026-12-10',
        extras: 20,
        discount: 10,
        gst: true,
        rate: 1000,
        status: 'returned',
      );
      await booking(shop, 'booking-b', 'customer-a', '2027-01-10', extras: 100);
      await booking(
        other,
        'booking-c',
        'customer-b',
        '2026-12-10',
        extras: 1000,
      );
      await db
          .into(db.localBookingItems)
          .insert(
            LocalBookingItemsCompanion.insert(
              id: 'line-a',
              shopId: shop,
              bookingId: 'booking-a',
              oneOffName: const Value('Table'),
              unit: 'piece',
              quantity: 2,
              rateRupees: 100,
              lossChargeRupees: 50,
              pricingMode: 'per_day',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.localDispatchRecords)
          .insert(
            LocalDispatchRecordsCompanion.insert(
              id: 'dispatch-a',
              shopId: shop,
              bookingId: 'booking-a',
              staffId: '',
              dispatchedAt: DateTime.utc(2026, 12, 12, 9),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.localDispatchLines)
          .insert(
            LocalDispatchLinesCompanion.insert(
              id: 'dispatch-line-a',
              shopId: shop,
              bookingId: 'booking-a',
              dispatchRecordId: 'dispatch-a',
              bookingItemId: 'line-a',
              quantity: 2,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.localReturnRecords)
          .insert(
            LocalReturnRecordsCompanion.insert(
              id: 'return-a',
              shopId: shop,
              bookingId: 'booking-a',
              staffId: '',
              returnedAt: DateTime.utc(2026, 12, 14, 9),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.localReturnLines)
          .insert(
            LocalReturnLinesCompanion.insert(
              id: 'return-line-a',
              shopId: shop,
              bookingId: 'booking-a',
              returnRecordId: 'return-a',
              bookingItemId: 'line-a',
              returnedQuantity: 1,
              damagedQuantity: 0,
              lostQuantity: 1,
              chargeOverrideRupees: const Value(90),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await payment(
        shop,
        'payment-a',
        'booking-a',
        200,
        DateTime.utc(2026, 12, 12),
      );
      await payment(
        shop,
        'payment-b',
        'booking-a',
        100,
        DateTime.utc(2027, 1, 5),
      );
      await payment(
        shop,
        'payment-c',
        'booking-b',
        50,
        DateTime.utc(2026, 12, 13),
      );
      await payment(
        other,
        'payment-d',
        'booking-c',
        800,
        DateTime.utc(2026, 12, 13),
      );

      const range = ReportRange('2026-12-01', '2026-12-31');
      final repo = ReportRepository(db);
      final report = await repo.load(shop, range, now: now);
      final bill = await FinanceRepository(db).statement(shop, 'booking-a');
      expect(bill.itemsRupees, 400);
      expect(bill.lossRupees, 90);
      expect(report.billedRupees, bill.grandTotalRupees);
      expect(report.openRupees, bill.dueRupees);
      expect(report.billedRupees, 550);
      expect(
        report.receivedRupees,
        250,
      ); // Includes a January event paid in December.
      expect(report.allDuesRupees, 300);
      expect(report.overdueRupees, 250);
      expect(report.bookingCounts['returned'], 1);
      expect(report.dispatches, 1);
      expect(report.returns, 1);
      expect(report.items.single.dispatched, 2);
      expect(report.items.single.returned, 1);
      expect(report.items.single.lost, 1);
      expect(report.lossRupees, 90);
      expect(report.customers.single.billedRupees, 550);
      expect(report.paymentModes['upi'], 250);
      final csv = utf8.decode(ReportDocument.csv(report, AppLocalizationsEn()));
      expect(csv, contains('"Meera"'));
      expect(csv, contains('"550"'));
      expect(
        csv.trim().split('\r\n').every((row) => row.split(',').length == 13),
        isTrue,
      );
      final pdf = await ReportDocument.pdf(report, AppLocalizationsEn());
      expect(pdf.sublist(0, 4), [37, 80, 68, 70]);

      final live = StreamIterator(repo.watch(shop, range));
      addTearDown(live.cancel);
      expect(await live.moveNext(), isTrue);
      expect(live.current.receivedRupees, 250);
      await payment(
        shop,
        'payment-e',
        'booking-a',
        10,
        DateTime.utc(2026, 12, 15),
      );
      expect(await live.moveNext().timeout(const Duration(seconds: 3)), isTrue);
      expect(live.current.receivedRupees, 260);
      final updated = await repo.load(shop, range, now: now);
      expect(updated.receivedRupees, 260);
      expect(updated.openRupees, 240);
      expect(updated.allDuesRupees, 290);
      await customer(shop, 'customer-same-name', 'Meera');
      await booking(
        shop,
        'booking-same-name',
        'customer-same-name',
        '2026-12-20',
        extras: 30,
      );
      final separate = await repo.load(shop, range, now: now);
      expect(separate.customers.length, 2);
      expect(separate.customers.map((row) => row.billedRupees), [550, 30]);
      await db.customStatement(
        'UPDATE local_customers SET name = ? WHERE id = ?',
        ['=1+1', 'customer-same-name'],
      );
      final safeCsv = utf8.decode(
        ReportDocument.csv(
          await repo.load(shop, range, now: now),
          AppLocalizationsEn(),
        ),
      );
      expect(safeCsv, contains('"\'=1+1"'));
    },
  );

  test('an empty report can still be exported', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final report = await ReportRepository(
      db,
    ).load(shop, const ReportRange('2026-12-01', '2026-12-31'), now: now);
    expect(report.bookingCount, 0);
    expect(ReportDocument.csv(report, AppLocalizationsEn()), isNotEmpty);
    expect(
      (await ReportDocument.pdf(report, AppLocalizationsEn())).sublist(0, 4),
      [37, 80, 68, 70],
    );
    final longReport = ReportSnapshot(
      range: report.range,
      bookingCounts: const {},
      bookings: const [],
      items: List.generate(
        120,
        (index) => ReportItemRow('Item $index', 'piece', 2, 1, 0, 1, 50),
      ),
      customers: const [],
      paymentModes: const {},
      billedRupees: 0,
      receivedRupees: 0,
      openRupees: 0,
      overdueRupees: 0,
      allDuesRupees: 0,
      dispatches: 0,
      returns: 0,
      todayDispatches: 0,
      todayReturns: 0,
      lossRupees: 6000,
    );
    expect(
      (await ReportDocument.pdf(
        longReport,
        AppLocalizationsEn(),
      )).sublist(0, 4),
      [37, 80, 68, 70],
    );
  });

  testWidgets('Hindi report fits phone and desktop widths', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final license = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'reports-test',
      shopId: shop,
      licenseType: 'lifetime',
      startsAt: now,
      expiresAt: null,
      graceDays: 7,
      checkedAt: now,
      lastObservedAt: now,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialLicenseProvider.overrideWithValue(license),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('hi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const ReportsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
