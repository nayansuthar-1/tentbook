import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../finance/finance_repository.dart';
import '../profile/profile_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepository(ref.watch(appDatabaseProvider)),
);

class ReportRange {
  const ReportRange(this.start, this.end);
  final String start;
  final String end;

  factory ReportRange.thisMonth(DateTime now) {
    final local = now.toLocal();
    return ReportRange(
      _date(DateTime(local.year, local.month, 1)),
      _date(DateTime(local.year, local.month + 1, 0)),
    );
  }

  static const all = ReportRange('0001-01-01', '9999-12-31');
  bool containsDate(String date) =>
      date.compareTo(start) >= 0 && date.compareTo(end) <= 0;
  bool containsTime(DateTime time) => containsDate(_date(time.toLocal()));
}

String _date(DateTime time) =>
    '${time.year.toString().padLeft(4, '0')}-'
    '${time.month.toString().padLeft(2, '0')}-'
    '${time.day.toString().padLeft(2, '0')}';

String reportStatusLabel(AppLocalizations s, String status) => switch (status) {
  'draft' => s.bookingDraft,
  'confirmed' => s.bookingConfirmed,
  'dispatched' => s.bookingDispatched,
  'returned' => s.bookingReturned,
  'closed' => s.bookingClosed,
  'cancelled' => s.bookingCancelled,
  _ => status,
};

String reportPaymentModeLabel(AppLocalizations s, String mode) =>
    switch (mode) {
      'cash' => s.financeCash,
      'upi' => s.financeUpi,
      'bank' => s.financeBank,
      _ => mode,
    };

class ReportItemRow {
  const ReportItemRow(
    this.name,
    this.unit,
    this.dispatched,
    this.returned,
    this.damaged,
    this.lost,
    this.lossRupees,
  );
  final String name;
  final String unit;
  final int dispatched;
  final int returned;
  final int damaged;
  final int lost;
  final int lossRupees;
}

class ReportCustomerRow {
  const ReportCustomerRow(this.name, this.bookings, this.billedRupees);
  final String name;
  final int bookings;
  final int billedRupees;
}

class ReportBookingRow {
  const ReportBookingRow(
    this.customer,
    this.date,
    this.status,
    this.billedRupees,
    this.paidRupees,
    this.dueRupees,
  );
  final String customer;
  final String date;
  final String status;
  final int billedRupees;
  final int paidRupees;
  final int dueRupees;
}

class ReportSnapshot {
  const ReportSnapshot({
    required this.range,
    required this.bookingCounts,
    required this.bookings,
    required this.items,
    required this.customers,
    required this.paymentModes,
    required this.billedRupees,
    required this.receivedRupees,
    required this.openRupees,
    required this.overdueRupees,
    required this.allDuesRupees,
    this.pendingCustomers = 0,
    this.overdueBookings = 0,
    required this.dispatches,
    required this.returns,
    required this.todayDispatches,
    required this.todayReturns,
    required this.lossRupees,
  });
  final ReportRange range;
  final Map<String, int> bookingCounts;
  final List<ReportBookingRow> bookings;
  final List<ReportItemRow> items;
  final List<ReportCustomerRow> customers;
  final Map<String, int> paymentModes;
  final int billedRupees;
  final int receivedRupees;
  final int openRupees;
  final int overdueRupees;
  final int allDuesRupees;
  final int pendingCustomers;
  final int overdueBookings;
  final int dispatches;
  final int returns;
  final int todayDispatches;
  final int todayReturns;
  final int lossRupees;
  int get bookingCount => bookingCounts.values.fold(0, (a, b) => a + b);
}

class ReportRepository {
  ReportRepository(this.database);
  final AppDatabase database;

  Stream<ReportSnapshot> watch(String shopId, ReportRange range) => database
      .customSelect(
        'SELECT 1 AS tick',
        readsFrom: {
          database.localBookings,
          database.localBookingItems,
          database.localCustomers,
          database.localItems,
          database.localDispatchRecords,
          database.localDispatchLines,
          database.localReturnRecords,
          database.localReturnLines,
          database.localPayments,
        },
      )
      .watch()
      .asyncMap((_) => load(shopId, range));

  Future<ReportSnapshot> load(
    String shopId,
    ReportRange range, {
    DateTime? now,
  }) => database.transaction(() async {
    final today = _date((now ?? DateTime.now()).toLocal());
    final bookings = await (database.select(
      database.localBookings,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    // Explicit queries keep the shop and tombstone boundaries visible.
    final customers = await (database.select(
      database.localCustomers,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final catalog = await (database.select(
      database.localItems,
    )..where((t) => t.shopId.equals(shopId))).get();
    final lines = await (database.select(
      database.localBookingItems,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final dispatches = await (database.select(
      database.localDispatchRecords,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final dispatchLines = await (database.select(
      database.localDispatchLines,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final returns = await (database.select(
      database.localReturnRecords,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final returnLines = await (database.select(
      database.localReturnLines,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();
    final payments = await (database.select(
      database.localPayments,
    )..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())).get();

    final bookingsById = {for (final row in bookings) row.id: row};
    final customersById = {for (final row in customers) row.id: row.name};
    final catalogById = {for (final row in catalog) row.id: row.name};
    final linesById = {for (final row in lines) row.id: row};
    final linesByBooking = <String, List<LocalBookingItem>>{};
    for (final row in lines) {
      (linesByBooking[row.bookingId] ??= []).add(row);
    }
    final returnsByBooking = <String, List<LocalReturnLine>>{};
    for (final row in returnLines) {
      (returnsByBooking[row.bookingId] ??= []).add(row);
    }
    final paymentsByBooking = <String, List<LocalPayment>>{};
    for (final row in payments) {
      (paymentsByBooking[row.bookingId] ??= []).add(row);
    }
    final bookingCounts = <String, int>{};
    final bookingRows = <ReportBookingRow>[];
    final customerTotals = <String, (String, int, int)>{};
    final paymentModes = <String, int>{};
    var billed = 0;
    var received = 0;
    var open = 0;
    var overdue = 0;
    var allDues = 0;
    final pendingCustomerIds = <String>{};
    var overdueBookings = 0;
    for (final booking in bookings) {
      final selected = range.containsDate(booking.eventStartDate);
      if (selected) {
        bookingCounts.update(
          booking.status,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
      }
      final totals = calculateBookingTotals(
        booking,
        linesByBooking[booking.id] ?? [],
        returnsByBooking[booking.id] ?? [],
        paymentsByBooking[booking.id] ?? [],
      );
      if (booking.status != 'cancelled') {
        allDues += totals.dueRupees > 0 ? totals.dueRupees : 0;
        if (totals.dueRupees > 0) {
          pendingCustomerIds.add(booking.customerId);
          if (booking.dueDate != null &&
              booking.dueDate!.compareTo(today) < 0) {
            overdueBookings++;
          }
        }
      }
      if (!selected) continue;
      final customerName =
          customersById[booking.customerId] ?? booking.customerId;
      bookingRows.add(
        ReportBookingRow(
          customerName,
          booking.eventStartDate,
          booking.status,
          booking.status == 'cancelled' ? 0 : totals.grandTotalRupees,
          totals.paidRupees,
          booking.status == 'cancelled' ? 0 : totals.dueRupees,
        ),
      );
      if (booking.status == 'cancelled') {
        continue;
      }
      billed += totals.grandTotalRupees;
      open += totals.dueRupees > 0 ? totals.dueRupees : 0;
      if (booking.dueDate != null &&
          booking.dueDate!.compareTo(today) < 0 &&
          totals.dueRupees > 0) {
        overdue += totals.dueRupees;
      }
      final prior = customerTotals[booking.customerId] ?? (customerName, 0, 0);
      customerTotals[booking.customerId] = (
        customerName,
        prior.$2 + 1,
        prior.$3 + totals.grandTotalRupees,
      );
    }
    for (final payment in payments) {
      if (!range.containsTime(payment.paidAt) ||
          !bookingsById.containsKey(payment.bookingId)) {
        continue;
      }
      received += payment.amountRupees;
      paymentModes.update(
        payment.mode,
        (value) => value + payment.amountRupees,
        ifAbsent: () => payment.amountRupees,
      );
    }
    final dispatchById = {for (final row in dispatches) row.id: row};
    final returnById = {for (final row in returns) row.id: row};
    final itemTotals = <String, _MutableItem>{};
    _MutableItem? itemFor(String bookingItemId) {
      final line = linesById[bookingItemId];
      if (line == null || !bookingsById.containsKey(line.bookingId)) {
        return null;
      }
      final key = line.itemId == null
          ? 'one-off:${line.id}'
          : 'catalog:${line.itemId}:${line.unit}';
      return itemTotals.putIfAbsent(
        key,
        () => _MutableItem(
          line.oneOffName ?? catalogById[line.itemId] ?? 'Item',
          line.unit,
        ),
      );
    }

    var dispatchCount = 0;
    var returnCount = 0;
    var todayDispatches = 0;
    var todayReturns = 0;
    for (final row in dispatches) {
      if (!bookingsById.containsKey(row.bookingId)) continue;
      if (_date(row.dispatchedAt.toLocal()) == today) todayDispatches++;
      if (range.containsTime(row.dispatchedAt)) dispatchCount++;
    }
    for (final row in dispatchLines) {
      final record = dispatchById[row.dispatchRecordId];
      if (record == null || !range.containsTime(record.dispatchedAt)) continue;
      itemFor(row.bookingItemId)?.dispatched += row.quantity;
    }
    for (final row in returns) {
      if (!bookingsById.containsKey(row.bookingId)) continue;
      if (_date(row.returnedAt.toLocal()) == today) todayReturns++;
      if (range.containsTime(row.returnedAt)) returnCount++;
    }
    var loss = 0;
    for (final row in returnLines) {
      final record = returnById[row.returnRecordId];
      if (record == null || !range.containsTime(record.returnedAt)) continue;
      final item = itemFor(row.bookingItemId);
      final bookingLine = linesById[row.bookingItemId];
      if (item == null || bookingLine == null) continue;
      final charge = row.chargeWaived
          ? 0
          : row.chargeOverrideRupees ??
                (row.damagedQuantity + row.lostQuantity) *
                    bookingLine.lossChargeRupees;
      item.returned += row.returnedQuantity;
      item.damaged += row.damagedQuantity;
      item.lost += row.lostQuantity;
      item.lossRupees += charge;
      loss += charge;
    }
    final itemRows = [
      for (final item in itemTotals.values)
        ReportItemRow(
          item.name,
          item.unit,
          item.dispatched,
          item.returned,
          item.damaged,
          item.lost,
          item.lossRupees,
        ),
    ]..sort((a, b) => b.dispatched.compareTo(a.dispatched));
    final customerRows = [
      for (final row in customerTotals.entries)
        ReportCustomerRow(row.value.$1, row.value.$2, row.value.$3),
    ]..sort((a, b) => b.billedRupees.compareTo(a.billedRupees));
    bookingRows.sort((a, b) => b.date.compareTo(a.date));
    return ReportSnapshot(
      range: range,
      bookingCounts: bookingCounts,
      bookings: bookingRows,
      items: itemRows,
      customers: customerRows,
      paymentModes: paymentModes,
      billedRupees: billed,
      receivedRupees: received,
      openRupees: open,
      overdueRupees: overdue,
      allDuesRupees: allDues,
      pendingCustomers: pendingCustomerIds.length,
      overdueBookings: overdueBookings,
      dispatches: dispatchCount,
      returns: returnCount,
      todayDispatches: todayDispatches,
      todayReturns: todayReturns,
      lossRupees: loss,
    );
  });
}

class _MutableItem {
  _MutableItem(this.name, this.unit);
  final String name;
  final String unit;
  int dispatched = 0;
  int returned = 0;
  int damaged = 0;
  int lost = 0;
  int lossRupees = 0;
}
