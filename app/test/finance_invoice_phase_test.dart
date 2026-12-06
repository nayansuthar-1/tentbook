import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image_codec;
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/core/app_theme.dart';
import 'package:tentbook_app/features/bookings/booking_item_repository.dart';
import 'package:tentbook_app/features/bookings/booking_repository.dart';
import 'package:tentbook_app/features/finance/finance_repository.dart';
import 'package:tentbook_app/features/finance/finance_screen.dart';
import 'package:tentbook_app/features/finance/invoice_document.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/onboarding/license_controller.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';
import 'package:tentbook_app/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = '00000000-0000-4000-8000-000000000abc';

  test(
    'integer bill, manual payments and immutable PDF invoice snapshot',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2026, 12, 1);
      await db
          .into(db.localShops)
          .insert(
            LocalShopsCompanion.insert(
              id: shop,
              shopId: shop,
              shopName: 'Test Tent House',
              ownerName: 'Owner',
              phone: '9876543210',
              createdAt: now,
              updatedAt: now,
            ),
          );
      final logo =
          'data:image/png;base64,${base64Encode(image_codec.encodePng(image_codec.Image(width: 1, height: 1)))}';
      await db.customStatement(
        'UPDATE local_shops SET logo_path = ? WHERE id = ?',
        [logo, shop],
      );
      final customer = await SyncRepository(
        db,
        DriftProfileRepository(db),
      ).saveCustomer(shop, name: 'Meera', phone: '9876543211');
      final bookings = BookingRepository(db);
      final booking = await bookings.save(
        shop,
        BookingDraft(
          customerId: customer,
          eventType: 'wedding',
          startDate: '2027-01-10',
          endDate: '2027-01-12',
        ),
      );
      await BookingItemRepository(db).saveOneOff(
        shop,
        booking,
        name: 'Table',
        unit: 'piece',
        quantity: 2,
        rateRupees: 101,
        lossChargeRupees: 50,
        pricingMode: 'per_day',
      );
      final finance = FinanceRepository(db);
      await finance.saveCharges(
        shop,
        booking,
        extras: 100,
        discount: 50,
        gstEnabled: true,
        gstBasisPoints: 1800,
        dueDate: '2027-01-20',
      );
      final before = await finance.statement(shop, booking);
      expect(before.itemsRupees, 606);
      expect(before.taxRupees, 118);
      expect(before.grandTotalRupees, 774);
      expect(before.statusAt(DateTime(2027, 1, 21)), 'overdue');
      await finance.addPayment(
        shop,
        booking,
        kind: 'advance',
        amountRupees: 200,
        mode: 'upi',
        paidAt: now,
      );
      final partiallyPaid = await finance.statement(shop, booking);
      expect(partiallyPaid.paidRupees, 200);
      expect(partiallyPaid.dueRupees, 574);
      expect(partiallyPaid.statusAt(DateTime(2027, 1, 19)), 'partial');
      final invoice = await finance.issueInvoice(shop, booking);
      expect(invoice.invoiceNumber, startsWith('TB-'));
      expect(invoice.grandTotalRupees, 774);
      expect(invoice.dueRupees, 574);
      expect(jsonDecode(invoice.snapshotJson)['lines'][0]['amountRupees'], 606);
      final pdf = await InvoiceDocument.build(invoice);
      expect(pdf.sublist(0, 4), [37, 80, 68, 70]);
      final receipt = await InvoiceDocument.build(invoice, receipt: true);
      expect(receipt.sublist(0, 4), [37, 80, 68, 70]);
      await finance.addPayment(
        shop,
        booking,
        kind: 'final',
        amountRupees: 574,
        mode: 'cash',
        paidAt: now,
      );
      expect(
        (await finance.statement(
          shop,
          booking,
        )).statusAt(DateTime(2027, 1, 21)),
        'paid',
      );
      expect((await finance.invoices(shop, booking)).single.paidRupees, 200);
      await db.customStatement(
        'UPDATE local_shops SET logo_path = ? WHERE id = ?',
        ['data:image/png;base64,invalid', shop],
      );
      final hindiInvoice = await finance.issueInvoice(
        shop,
        booking,
        languageCode: 'hi',
      );
      expect(jsonDecode(hindiInvoice.snapshotJson)['languageCode'], 'hi');
      expect((await InvoiceDocument.build(hindiInvoice)).sublist(0, 4), [
        37,
        80,
        68,
        70,
      ]);
      final backup = await BackupService(db).export(shop);
      final restored = AppDatabase(NativeDatabase.memory());
      addTearDown(restored.close);
      await BackupService(restored).restore(backup, shop);
      expect(
        (await FinanceRepository(restored).invoices(shop, booking)).length,
        2,
      );
    },
  );

  testWidgets('Hindi bill and invoice actions fit phone and desktop', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now().toUtc();
    await db
        .into(db.localShops)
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
    final customer = await SyncRepository(
      db,
      DriftProfileRepository(db),
    ).saveCustomer(shop, name: 'Meera', phone: '9876543211');
    final booking = await BookingRepository(db).save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-10',
        endDate: '2027-01-12',
      ),
    );
    await FinanceRepository(db).issueInvoice(shop, booking, languageCode: 'hi');
    final license = LicenseSnapshot(
      licenseKey: 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD',
      phone: '9876543210',
      deviceId: 'finance-test',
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
          appDatabaseProvider.overrideWithValue(db),
          initialLicenseProvider.overrideWithValue(license),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('hi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: FinanceBookingScreen(bookingId: booking),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FinanceBookingScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
