import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as image_codec;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/generated/app_localizations_en.dart';
import '../../l10n/generated/app_localizations_hi.dart';

class InvoiceDocument {
  const InvoiceDocument._();

  static AppLocalizations _strings(Map<String, dynamic> data) =>
      data['languageCode'] == 'hi'
      ? AppLocalizationsHi()
      : AppLocalizationsEn();

  static String _kind(AppLocalizations s, String value) => switch (value) {
    'advance' => s.financeAdvance,
    'deposit' => s.financeDeposit,
    'partial' => s.financePartialPayment,
    _ => s.financeFinalPayment,
  };

  static String _mode(AppLocalizations s, String value) => switch (value) {
    'cash' => s.financeCash,
    'upi' => s.financeUpi,
    _ => s.financeBank,
  };

  static String money(int value) =>
      '₹${NumberFormat.decimalPattern('en_IN').format(value)}';

  static Future<Uint8List> build(
    LocalInvoice invoice, {
    bool receipt = false,
  }) async {
    final data = jsonDecode(invoice.snapshotJson) as Map<String, dynamic>;
    final strings = _strings(data);
    final font = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoSansDevanagari.ttf'),
    );
    final doc = pw.Document();
    final small = receipt;
    final normal = pw.TextStyle(font: font, fontSize: small ? 8 : 10);
    final bold = pw.TextStyle(
      font: font,
      fontSize: small ? 9 : 11,
      fontWeight: pw.FontWeight.bold,
    );
    pw.Widget row(String name, int amount, {bool strong = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(name, style: strong ? bold : normal)),
          pw.Text(money(amount), style: strong ? bold : normal),
        ],
      ),
    );
    final lines = (data['lines'] as List).cast<Map<String, dynamic>>();
    final logoPath = data['logoPath'] as String?;
    pw.Widget? logo;
    if (logoPath != null &&
        logoPath.startsWith('data:image/') &&
        logoPath.contains(',')) {
      try {
        final bytes = base64Decode(logoPath.split(',').last);
        if (image_codec.decodeImage(bytes) == null) {
          throw const FormatException('Invalid logo image');
        }
        logo = pw.Image(
          pw.MemoryImage(bytes),
          width: small ? 38 : 55,
          height: small ? 38 : 55,
        );
      } catch (_) {
        // A corrupt optional logo must not prevent invoice export.
      }
    }
    final content = <pw.Widget>[
      ?logo,
      pw.Text(
        data['shopName'] as String? ?? '',
        style: pw.TextStyle(
          font: font,
          fontSize: small ? 13 : 19,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      if ((data['shopAddress'] as String?)?.isNotEmpty == true)
        pw.Text(data['shopAddress'] as String, style: normal),
      pw.Text(data['shopPhone'] as String? ?? '', style: normal),
      if ((data['gstin'] as String?)?.isNotEmpty == true)
        pw.Text('GSTIN: ${data['gstin']}', style: normal),
      pw.SizedBox(height: 10),
      pw.Text(
        '${strings.financeInvoiceDocument} ${invoice.invoiceNumber}',
        style: bold,
      ),
      pw.Text(
        '${strings.financeIssued}: ${DateFormat('dd MMM yyyy').format(invoice.issuedAt.toLocal())}',
        style: normal,
      ),
      pw.SizedBox(height: 8),
      pw.Text(
        '${strings.financeBillTo}: ${data['customerName'] ?? ''}',
        style: bold,
      ),
      if ((data['customerPhone'] as String?)?.isNotEmpty == true)
        pw.Text(data['customerPhone'] as String, style: normal),
      if ((data['customerAddress'] as String?)?.isNotEmpty == true)
        pw.Text(data['customerAddress'] as String, style: normal),
      pw.Text(
        '${strings.financeEvent}: ${data['eventStartDate']} – ${data['eventEndDate']}',
        style: normal,
      ),
      pw.Divider(),
      for (final line in lines) ...[
        pw.Text(line['name'] as String, style: bold),
        row(
          '${line['quantity']} ${line['unit']} × ${money((line['rateRupees'] as num).toInt())}'
          '${line['pricingMode'] == 'per_day' ? ' × ${line['days']} days' : ''}',
          (line['amountRupees'] as num).toInt(),
        ),
      ],
      pw.Divider(),
      row(strings.financeItems, (data['itemsRupees'] as num).toInt()),
      if ((data['extraChargesRupees'] as num).toInt() > 0)
        row(
          strings.financeExtraCharges,
          (data['extraChargesRupees'] as num).toInt(),
        ),
      if ((data['lossRupees'] as num).toInt() > 0)
        row(strings.financeLoss, (data['lossRupees'] as num).toInt()),
      if ((data['discountRupees'] as num).toInt() > 0)
        row(
          strings.financeDiscountLabel,
          -(data['discountRupees'] as num).toInt(),
        ),
      if (data['gstEnabled'] == true)
        row(
          '${strings.financeTax} (${(data['gstBasisPoints'] as num).toInt() / 100}%)',
          (data['taxRupees'] as num).toInt(),
        ),
      pw.Divider(),
      row(strings.financeTotal, invoice.grandTotalRupees, strong: true),
      row(strings.financePaid, invoice.paidRupees),
      row(strings.financeBalanceDue, invoice.dueRupees, strong: true),
      if ((data['payments'] as List).isNotEmpty) ...[
        pw.SizedBox(height: 8),
        pw.Text(strings.financePaymentsReceived, style: bold),
        for (final payment
            in (data['payments'] as List).cast<Map<String, dynamic>>())
          row(
            '${_kind(strings, payment['kind'] as String)} · '
            '${_mode(strings, payment['mode'] as String)} · '
            '${(payment['paidAt'] as String).substring(0, 10)}',
            (payment['amountRupees'] as num).toInt(),
          ),
      ],
      if (data['dueDate'] != null)
        pw.Text('${strings.financeDueDate}: ${data['dueDate']}', style: normal),
      if ((data['upiId'] as String?)?.isNotEmpty == true)
        pw.Text('UPI: ${data['upiId']}', style: normal),
      if ((data['terms'] as String?)?.isNotEmpty == true) ...[
        pw.SizedBox(height: 10),
        pw.Text(strings.financeTerms, style: bold),
        pw.Text(data['terms'] as String, style: normal),
      ],
      if ((data['footer'] as String?)?.isNotEmpty == true) ...[
        pw.SizedBox(height: 10),
        pw.Text(data['footer'] as String, style: normal),
      ],
    ];
    doc.addPage(
      pw.MultiPage(
        pageFormat: small
            ? PdfPageFormat(
                80 * PdfPageFormat.mm,
                297 * PdfPageFormat.mm,
                marginAll: 5 * PdfPageFormat.mm,
              )
            : PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (_) => content,
      ),
    );
    return doc.save();
  }

  static Future<void> printInvoice(
    LocalInvoice invoice, {
    bool receipt = false,
  }) async {
    final bytes = await build(invoice, receipt: receipt);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: '${invoice.invoiceNumber}.pdf',
    );
  }

  static Future<void> shareInvoice(LocalInvoice invoice) async {
    final data = jsonDecode(invoice.snapshotJson) as Map<String, dynamic>;
    final strings = _strings(data);
    final bytes = await build(invoice);
    final message =
        '${data['customerName']} · ${strings.financeInvoiceDocument} '
        '${invoice.invoiceNumber} · ${strings.financeTotal}: '
        '${money(invoice.grandTotalRupees)} · ${strings.financePaid}: '
        '${money(invoice.paidRupees)} · ${strings.financeDue}: '
        '${money(invoice.dueRupees)}'
        '${data['dueDate'] == null ? '' : ' · ${strings.financeDueDate}: ${data['dueDate']}'}';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            name: '${invoice.invoiceNumber}.pdf',
            mimeType: 'application/pdf',
          ),
        ],
        text: message,
      ),
    );
  }

  static Future<void> remind(
    LocalInvoice invoice, {
    required int currentDueRupees,
    String? currentDueDate,
  }) async {
    final data = jsonDecode(invoice.snapshotJson) as Map<String, dynamic>;
    final strings = _strings(data);
    final phone = (data['customerPhone'] as String? ?? '').replaceAll(
      RegExp(r'\D'),
      '',
    );
    if (phone.isEmpty) throw StateError('Customer phone is missing');
    final destination = phone.length == 10 ? '91$phone' : phone;
    final message =
        '${data['customerName']} · ${strings.financeDue}: '
        '${money(currentDueRupees)} · ${strings.financeInvoiceDocument} '
        '${invoice.invoiceNumber}'
        '${currentDueDate == null ? '' : ' · ${strings.financeDueDate}: $currentDueDate'}';
    final uri = Uri.https('wa.me', '/$destination', {'text': message});
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw StateError('Could not open WhatsApp');
    }
  }
}
