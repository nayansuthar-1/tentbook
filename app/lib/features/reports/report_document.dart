import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/app_format.dart';
import '../../l10n/generated/app_localizations.dart';
import 'report_repository.dart';

class ReportDocument {
  const ReportDocument._();

  static String _cell(String value) {
    // Spreadsheet programs treat cells beginning with these characters as formulas.
    if (RegExp(r'^[\s]*[=+@\-]').hasMatch(value) &&
        !RegExp(r'^-\d+$').hasMatch(value)) {
      value = "'$value";
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  static Uint8List csv(ReportSnapshot report, AppLocalizations s) {
    final rows = <List<String>>[
      [
        'section',
        'name',
        'date',
        'status',
        'bookings',
        'dispatched',
        'returned',
        'damaged',
        'lost',
        'billed_inr',
        'paid_inr',
        'due_inr',
        'loss_inr',
      ],
    ];
    void add(
      String section, {
      String name = '',
      String date = '',
      String status = '',
      int? bookings,
      int? dispatched,
      int? returned,
      int? damaged,
      int? lost,
      int? billed,
      int? paid,
      int? due,
      int? loss,
    }) {
      rows.add([
        section,
        name,
        date,
        status,
        bookings?.toString() ?? '',
        dispatched?.toString() ?? '',
        returned?.toString() ?? '',
        damaged?.toString() ?? '',
        lost?.toString() ?? '',
        billed?.toString() ?? '',
        paid?.toString() ?? '',
        due?.toString() ?? '',
        loss?.toString() ?? '',
      ]);
    }

    add(
      s.reports,
      name: '${report.range.start} / ${report.range.end}',
      bookings: report.bookingCount,
      dispatched: report.dispatches,
      returned: report.returns,
      billed: report.billedRupees,
      paid: report.receivedRupees,
      due: report.openRupees,
      loss: report.lossRupees,
    );
    add(s.reportOverdue, due: report.overdueRupees);
    for (final entry in report.bookingCounts.entries) {
      add(
        s.reportBookingsByStatus,
        status: reportStatusLabel(s, entry.key),
        bookings: entry.value,
      );
    }
    for (final row in report.bookings) {
      add(
        s.bookings,
        name: row.customer,
        date: row.date,
        status: reportStatusLabel(s, row.status),
        billed: row.billedRupees,
        paid: row.paidRupees,
        due: row.dueRupees,
      );
    }
    for (final row in report.items) {
      add(
        s.reportMovement,
        name: '${row.name} (${row.unit})',
        dispatched: row.dispatched,
        returned: row.returned,
        damaged: row.damaged,
        lost: row.lost,
        loss: row.lossRupees,
      );
    }
    for (final row in report.items.take(10)) {
      if (row.dispatched > 0) {
        add(
          s.reportTopItems,
          name: '${row.name} (${row.unit})',
          dispatched: row.dispatched,
        );
      }
    }
    for (final row in report.customers) {
      add(
        s.reportTopCustomers,
        name: row.name,
        bookings: row.bookings,
        billed: row.billedRupees,
      );
    }
    for (final entry in report.paymentModes.entries) {
      add(
        s.reportCashReceived,
        name: reportPaymentModeLabel(s, entry.key),
        paid: entry.value,
      );
    }
    return Uint8List.fromList(
      utf8.encode(
        '\uFEFF${rows.map((row) => row.map(_cell).join(',')).join('\r\n')}\r\n',
      ),
    );
  }

  static Future<Uint8List> pdf(
    ReportSnapshot report,
    AppLocalizations s,
  ) async {
    final font = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSansDevanagari.ttf'),
    );
    final doc = pw.Document();
    final normal = pw.TextStyle(font: font, fontSize: 9);
    final heading = pw.TextStyle(
      font: font,
      fontSize: 13,
      fontWeight: pw.FontWeight.bold,
    );
    pw.Widget table(List<String> headers, List<List<String>> rows) =>
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: rows,
          headerStyle: normal.copyWith(fontWeight: pw.FontWeight.bold),
          cellStyle: normal,
          cellPadding: const pw.EdgeInsets.all(4),
        );
    pw.Widget summaryRow(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(label, style: normal)),
          pw.Text(value, style: normal),
        ],
      ),
    );
    final content = <pw.Widget>[
      pw.Text(
        s.reports,
        style: pw.TextStyle(
          font: font,
          fontSize: 20,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.Text('${report.range.start} – ${report.range.end}', style: normal),
      pw.SizedBox(height: 8),
      pw.Text(s.reportDateBasis, style: normal),
      pw.SizedBox(height: 12),
      summaryRow(s.reportBookingCount, '${report.bookingCount}'),
      summaryRow(s.reportDispatches, '${report.dispatches}'),
      summaryRow(s.reportReturns, '${report.returns}'),
      summaryRow(s.reportBilled, AppFormat.rupees(report.billedRupees)),
      summaryRow(s.reportCashReceived, AppFormat.rupees(report.receivedRupees)),
      summaryRow(s.reportOpen, AppFormat.rupees(report.openRupees)),
      summaryRow(s.reportOverdue, AppFormat.rupees(report.overdueRupees)),
      summaryRow(s.reportLossCharges, AppFormat.rupees(report.lossRupees)),
      pw.SizedBox(height: 12),
      pw.Text(s.reportBookingsByStatus, style: heading),
      table(
        [s.bookingStatus, s.reportBookingCount],
        [
          for (final entry in report.bookingCounts.entries)
            [reportStatusLabel(s, entry.key), '${entry.value}'],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(s.reportMovement, style: heading),
      table(
        [
          s.catalogName,
          s.dispatch,
          s.returnReturned,
          s.returnDamaged,
          s.returnLost,
          s.reportLossCharges,
        ],
        [
          for (final row in report.items)
            [
              '${row.name} (${row.unit})',
              '${row.dispatched}',
              '${row.returned}',
              '${row.damaged}',
              '${row.lost}',
              AppFormat.rupees(row.lossRupees),
            ],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(s.reportTopItems, style: heading),
      table(
        [s.catalogName, s.reportDispatches],
        [
          for (final row in report.items.take(10))
            if (row.dispatched > 0) [row.name, '${row.dispatched}'],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(s.reportTopCustomers, style: heading),
      table(
        [s.bookingCustomer, s.reportBookingCount, s.reportBilled],
        [
          for (final row in report.customers)
            [row.name, '${row.bookings}', AppFormat.rupees(row.billedRupees)],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(s.reportCashReceived, style: heading),
      table(
        [s.financeMode, s.reportCashReceived],
        [
          for (final entry in report.paymentModes.entries)
            [
              reportPaymentModeLabel(s, entry.key),
              AppFormat.rupees(entry.value),
            ],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(s.bookings, style: heading),
      table(
        [
          s.bookingCustomer,
          s.bookingStart,
          s.bookingStatus,
          s.reportBilled,
          s.financePaid,
          s.financeDue,
        ],
        [
          for (final row in report.bookings)
            [
              row.customer,
              row.date,
              reportStatusLabel(s, row.status),
              AppFormat.rupees(row.billedRupees),
              AppFormat.rupees(row.paidRupees),
              AppFormat.rupees(row.dueRupees),
            ],
        ],
      ),
    ];
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        maxPages: 1000,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (_) => content,
      ),
    );
    return doc.save();
  }
}
