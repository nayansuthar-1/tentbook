import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(ref.watch(appDatabaseProvider)),
);

class BookingStatement {
  const BookingStatement({
    required this.booking,
    required this.lines,
    required this.payments,
    required this.itemsRupees,
    required this.lossRupees,
    required this.taxRupees,
    required this.grandTotalRupees,
    required this.paidRupees,
  });
  final LocalBooking booking;
  final List<Map<String, dynamic>> lines;
  final List<LocalPayment> payments;
  final int itemsRupees;
  final int lossRupees;
  final int taxRupees;
  final int grandTotalRupees;
  final int paidRupees;
  int get dueRupees => grandTotalRupees - paidRupees;
  String statusAt(DateTime now) {
    if (dueRupees <= 0) return 'paid';
    final today = now.toLocal().toIso8601String().substring(0, 10);
    if (booking.dueDate != null && booking.dueDate!.compareTo(today) < 0) {
      return 'overdue';
    }
    return paidRupees > 0 ? 'partial' : 'pending';
  }
}

// Keep report and booking-screen totals on the same integer-rupee calculation.
class BookingTotals {
  const BookingTotals({
    required this.itemsRupees,
    required this.lossRupees,
    required this.taxRupees,
    required this.grandTotalRupees,
    required this.paidRupees,
  });
  final int itemsRupees;
  final int lossRupees;
  final int taxRupees;
  final int grandTotalRupees;
  final int paidRupees;
  int get dueRupees => grandTotalRupees - paidRupees;
}

BookingTotals calculateBookingTotals(
  LocalBooking booking,
  Iterable<LocalBookingItem> bookingLines,
  Iterable<LocalReturnLine> returnLines,
  Iterable<LocalPayment> payments,
) {
  final days =
      DateTime.parse('${booking.eventEndDate}T00:00:00Z')
          .difference(DateTime.parse('${booking.eventStartDate}T00:00:00Z'))
          .inDays +
      1;
  final lines = bookingLines.toList();
  final rates = {for (final line in lines) line.id: line.lossChargeRupees};
  final items = lines.fold<int>(
    0,
    (sum, line) =>
        sum +
        line.quantity *
            line.rateRupees *
            (line.pricingMode == 'per_day' ? days : 1),
  );
  final loss = returnLines.fold<int>(
    0,
    (sum, line) =>
        sum +
        (line.chargeWaived
            ? 0
            : line.chargeOverrideRupees ??
                  (line.lostQuantity + line.damagedQuantity) *
                      (rates[line.bookingItemId] ?? 0)),
  );
  final taxable =
      (items + loss + booking.extraChargesRupees - booking.discountRupees)
          .clamp(0, 1 << 62);
  final tax = booking.gstEnabled
      ? (taxable * booking.gstBasisPoints + 5000) ~/ 10000
      : 0;
  final paid = payments.fold<int>(
    0,
    (sum, payment) => sum + payment.amountRupees,
  );
  return BookingTotals(
    itemsRupees: items,
    lossRupees: loss,
    taxRupees: tax,
    grandTotalRupees: taxable + tax,
    paidRupees: paid,
  );
}

class FinanceRepository {
  FinanceRepository(this.database);
  final AppDatabase database;

  Future<List<SyncOutboxData>> pending(String shopId, String type) =>
      (database.select(database.syncOutbox)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.entityType.equals(type) &
                  t.lastError.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
          .get();

  Future<List<SyncOutboxData>> conflicts(String shopId) =>
      (database.select(database.syncOutbox)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.lastError.equals('conflict') &
                  (t.entityType.equals('booking_finance') |
                      t.entityType.equals('payment') |
                      t.entityType.equals('invoice')),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
          .get();

  Future<Map<String, dynamic>?> syncData(
    String shopId,
    String type,
    String id,
  ) async {
    if (type == 'booking_finance') {
      final b =
          await (database.select(database.localBookings)
                ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
              .getSingleOrNull();
      return b == null
          ? null
          : {
              'extraChargesRupees': b.extraChargesRupees,
              'discountRupees': b.discountRupees,
              'gstEnabled': b.gstEnabled,
              'gstBasisPoints': b.gstBasisPoints,
              'dueDate': b.dueDate,
            };
    }
    if (type == 'payment') {
      final p =
          await (database.select(database.localPayments)
                ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
              .getSingleOrNull();
      return p == null
          ? null
          : {
              'bookingId': p.bookingId,
              'kind': p.kind,
              'amountRupees': p.amountRupees,
              'mode': p.mode,
              'paidAt': p.paidAt.toUtc().toIso8601String(),
              'note': p.note,
            };
    }
    if (type == 'invoice') {
      final i =
          await (database.select(database.localInvoices)
                ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
              .getSingleOrNull();
      return i == null
          ? null
          : {
              'bookingId': i.bookingId,
              'invoiceNumber': i.invoiceNumber,
              'issuedAt': i.issuedAt.toUtc().toIso8601String(),
              'snapshot': jsonDecode(i.snapshotJson) as Map<String, dynamic>,
              'grandTotalRupees': i.grandTotalRupees,
              'paidRupees': i.paidRupees,
              'dueRupees': i.dueRupees,
            };
    }
    return null;
  }

  Future<BookingStatement> statement(String shopId, String bookingId) async {
    final booking =
        await (database.select(database.localBookings)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.id.equals(bookingId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (booking == null) throw StateError('Booking not found');
    final bookingLines =
        await (database.select(database.localBookingItems)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            ))
            .get();
    final catalog = await (database.select(
      database.localItems,
    )..where((t) => t.shopId.equals(shopId))).get();
    final names = {for (final item in catalog) item.id: item.name};
    final days =
        DateTime.parse('${booking.eventEndDate}T00:00:00Z')
            .difference(DateTime.parse('${booking.eventStartDate}T00:00:00Z'))
            .inDays +
        1;
    final lines = <Map<String, dynamic>>[];
    for (final line in bookingLines) {
      final amount =
          line.quantity *
          line.rateRupees *
          (line.pricingMode == 'per_day' ? days : 1);
      lines.add({
        'name': line.oneOffName ?? names[line.itemId] ?? 'Item',
        'quantity': line.quantity,
        'unit': line.unit,
        'rateRupees': line.rateRupees,
        'pricingMode': line.pricingMode,
        'days': line.pricingMode == 'per_day' ? days : 1,
        'amountRupees': amount,
      });
    }
    final returns =
        await (database.select(database.localReturnLines)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            ))
            .get();
    final payments =
        await (database.select(database.localPayments)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.bookingId.equals(bookingId) &
                    t.deletedAt.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.paidAt)]))
            .get();
    final totals = calculateBookingTotals(
      booking,
      bookingLines,
      returns,
      payments,
    );
    return BookingStatement(
      booking: booking,
      lines: lines,
      payments: payments,
      itemsRupees: totals.itemsRupees,
      lossRupees: totals.lossRupees,
      taxRupees: totals.taxRupees,
      grandTotalRupees: totals.grandTotalRupees,
      paidRupees: totals.paidRupees,
    );
  }

  Future<void> saveCharges(
    String shopId,
    String bookingId, {
    required int extras,
    required int discount,
    required bool gstEnabled,
    required int gstBasisPoints,
    String? dueDate,
  }) async {
    final parsedDueDate = dueDate == null ? null : DateTime.tryParse(dueDate);
    final normalizedDueDate = parsedDueDate == null
        ? null
        : '${parsedDueDate.year.toString().padLeft(4, '0')}-'
              '${parsedDueDate.month.toString().padLeft(2, '0')}-'
              '${parsedDueDate.day.toString().padLeft(2, '0')}';
    if (extras < 0 ||
        extras > 1000000000 ||
        discount < 0 ||
        discount > 1000000000 ||
        gstBasisPoints < 0 ||
        gstBasisPoints > 10000 ||
        (dueDate != null && dueDate != normalizedDueDate)) {
      throw ArgumentError('Invalid finance details');
    }
    final booking =
        await (database.select(database.localBookings)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.id.equals(bookingId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (booking == null || booking.status == 'cancelled') {
      throw StateError('Booking is unavailable');
    }
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      await (database.update(
        database.localBookings,
      )..where((t) => t.shopId.equals(shopId) & t.id.equals(bookingId))).write(
        LocalBookingsCompanion(
          extraChargesRupees: Value(extras),
          discountRupees: Value(discount),
          gstEnabled: Value(gstEnabled),
          gstBasisPoints: Value(gstBasisPoints),
          dueDate: Value(dueDate),
          updatedAt: Value(now),
        ),
      );
      await _queue(shopId, 'booking_finance', bookingId, now);
    });
  }

  Future<String> addPayment(
    String shopId,
    String bookingId, {
    required String kind,
    required int amountRupees,
    required String mode,
    required DateTime paidAt,
    String? note,
  }) async {
    if (!['advance', 'deposit', 'partial', 'final'].contains(kind) ||
        !['cash', 'upi', 'bank'].contains(mode) ||
        amountRupees <= 0 ||
        amountRupees > 1000000000 ||
        (note?.length ?? 0) > 2000) {
      throw ArgumentError('Invalid payment');
    }
    final booking =
        await (database.select(database.localBookings)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.id.equals(bookingId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (booking == null || booking.status == 'cancelled') {
      throw StateError('Booking is unavailable');
    }
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      await database
          .into(database.localPayments)
          .insert(
            LocalPaymentsCompanion.insert(
              id: id,
              shopId: shopId,
              bookingId: bookingId,
              kind: kind,
              amountRupees: amountRupees,
              mode: mode,
              paidAt: paidAt.toUtc(),
              note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _queue(shopId, 'payment', id, now);
    });
    return id;
  }

  Future<LocalInvoice> issueInvoice(
    String shopId,
    String bookingId, {
    String languageCode = 'en',
  }) async {
    final statement = await this.statement(shopId, bookingId);
    final customer =
        await (database.select(database.localCustomers)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.id.equals(statement.booking.customerId),
            ))
            .getSingle();
    final shop = await (database.select(
      database.localShops,
    )..where((t) => t.id.equals(shopId))).getSingle();
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    final number =
        'TB-${now.year}-${id.replaceAll('-', '').substring(0, 12).toUpperCase()}';
    final snapshot = <String, dynamic>{
      'languageCode': languageCode == 'hi' ? 'hi' : 'en',
      'shopName': shop.shopName,
      'shopPhone': shop.phone,
      'shopAddress': shop.address,
      'gstin': shop.gstin,
      'upiId': shop.upiId,
      'logoPath': shop.logoPath,
      'footer': shop.invoiceFooter,
      'terms': shop.invoiceTerms,
      'customerName': customer.name,
      'customerPhone': customer.phone,
      'customerAddress': customer.address,
      'venue': statement.booking.venue,
      'eventStartDate': statement.booking.eventStartDate,
      'eventEndDate': statement.booking.eventEndDate,
      'dueDate': statement.booking.dueDate,
      'lines': statement.lines,
      'itemsRupees': statement.itemsRupees,
      'extraChargesRupees': statement.booking.extraChargesRupees,
      'discountRupees': statement.booking.discountRupees,
      'lossRupees': statement.lossRupees,
      'gstEnabled': statement.booking.gstEnabled,
      'gstBasisPoints': statement.booking.gstBasisPoints,
      'taxRupees': statement.taxRupees,
      'payments': [
        for (final payment in statement.payments)
          {
            'kind': payment.kind,
            'amountRupees': payment.amountRupees,
            'mode': payment.mode,
            'paidAt': payment.paidAt.toIso8601String(),
          },
      ],
    };
    final snapshotJson = jsonEncode(snapshot);
    if (statement.grandTotalRupees > 1000000000 ||
        statement.paidRupees < 0 ||
        statement.paidRupees > 1000000000 ||
        statement.dueRupees.abs() > 1000000000 ||
        snapshotJson.length > 1500000) {
      throw ArgumentError('Invoice exceeds supported limits');
    }
    await database.transaction(() async {
      await database
          .into(database.localInvoices)
          .insert(
            LocalInvoicesCompanion.insert(
              id: id,
              shopId: shopId,
              bookingId: bookingId,
              invoiceNumber: number,
              issuedAt: now,
              snapshotJson: snapshotJson,
              grandTotalRupees: statement.grandTotalRupees,
              paidRupees: statement.paidRupees,
              dueRupees: statement.dueRupees,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _queue(shopId, 'invoice', id, now);
    });
    return (database.select(
      database.localInvoices,
    )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).getSingle();
  }

  Future<List<LocalInvoice>> invoices(String shopId, String bookingId) =>
      (database.select(database.localInvoices)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.issuedAt)]))
          .get();

  Future<List<LocalPayment>> payments(String shopId, String bookingId) =>
      (database.select(database.localPayments)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.paidAt)]))
          .get();

  Future<void> _queue(
    String shopId,
    String type,
    String id,
    DateTime now,
  ) async {
    await (database.delete(database.syncOutbox)..where(
          (t) =>
              t.shopId.equals(shopId) &
              t.entityType.equals(type) &
              t.entityId.equals(id),
        ))
        .go();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            shopId: shopId,
            entityType: type,
            entityId: id,
            operation: 'upsert',
            queuedAt: now,
          ),
        );
  }
}
