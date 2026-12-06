import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import 'report_document.dart';
import 'report_repository.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late ReportRange range = ReportRange.thisMonth(DateTime.now());
  bool exporting = false;

  Future<void> _chooseRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: range == ReportRange.all
          ? null
          : DateTimeRange(
              start: DateTime.parse(range.start),
              end: DateTime.parse(range.end),
            ),
    );
    if (picked == null || !mounted) return;
    setState(
      () => range = ReportRange(
        picked.start.toIso8601String().substring(0, 10),
        picked.end.toIso8601String().substring(0, 10),
      ),
    );
  }

  Future<void> _export(ReportSnapshot report, bool pdf) async {
    final strings = AppLocalizations.of(context);
    setState(() => exporting = true);
    try {
      final bytes = pdf
          ? await ReportDocument.pdf(report, strings)
          : ReportDocument.csv(report, strings);
      final suffix = pdf ? 'pdf' : 'csv';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'tentbook-report-${range.start}-${range.end}.$suffix',
              mimeType: pdf ? 'application/pdf' : 'text/csv',
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.reportExportFailed)));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final shopId = ref.watch(licenseControllerProvider).snapshot?.shopId;
    if (shopId == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(title: Text(strings.reports)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.maxContentWidth,
          ),
          child: StreamBuilder<ReportSnapshot>(
            stream: ref.read(reportRepositoryProvider).watch(shopId, range),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text(strings.reportLoadFailed));
              }
              final report = snapshot.data;
              if (report == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Text(
                    strings.reportPeriod,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _chooseRange,
                        icon: const Icon(Icons.date_range),
                        label: Text(
                          range == ReportRange.all
                              ? strings.reportAllTime
                              : '${range.start} – ${range.end}',
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => range = ReportRange.thisMonth(DateTime.now()),
                        ),
                        child: Text(strings.reportThisMonth),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => range = ReportRange.all),
                        child: Text(strings.reportAllTime),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.reportDateBasis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _metric(
                        strings.reportBookingCount,
                        '${report.bookingCount}',
                        Icons.event_note_outlined,
                      ),
                      _metric(
                        strings.reportDispatches,
                        '${report.dispatches}',
                        Icons.local_shipping_outlined,
                      ),
                      _metric(
                        strings.reportReturns,
                        '${report.returns}',
                        Icons.assignment_return_outlined,
                      ),
                      _metric(
                        strings.reportBilled,
                        AppFormat.rupees(report.billedRupees),
                        Icons.receipt_long_outlined,
                      ),
                      _metric(
                        strings.reportCashReceived,
                        AppFormat.rupees(report.receivedRupees),
                        Icons.payments_outlined,
                      ),
                      _metric(
                        strings.reportOpen,
                        AppFormat.rupees(report.openRupees),
                        Icons.currency_rupee,
                      ),
                      _metric(
                        strings.reportOverdue,
                        AppFormat.rupees(report.overdueRupees),
                        Icons.schedule_outlined,
                      ),
                      _metric(
                        strings.reportLossCharges,
                        AppFormat.rupees(report.lossRupees),
                        Icons.warning_amber_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: exporting
                            ? null
                            : () => unawaited(_export(report, false)),
                        icon: const Icon(Icons.table_view_outlined),
                        label: Text(strings.reportExportCsv),
                      ),
                      OutlinedButton.icon(
                        onPressed: exporting
                            ? null
                            : () => unawaited(_export(report, true)),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: Text(strings.reportExportPdf),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _section(strings.reportBookingsByStatus, [
                    for (final entry in report.bookingCounts.entries)
                      ListTile(
                        dense: true,
                        title: Text(reportStatusLabel(strings, entry.key)),
                        trailing: Text('${entry.value}'),
                      ),
                  ], strings),
                  _section(strings.reportMovement, [
                    for (final item in report.items.take(20))
                      ListTile(
                        dense: true,
                        title: Text('${item.name} (${item.unit})'),
                        subtitle: Text(
                          '${strings.reportDispatches}: ${item.dispatched}  ·  '
                          '${strings.returnReturned}: ${item.returned}  ·  '
                          '${strings.returnDamaged}: ${item.damaged}  ·  '
                          '${strings.returnLost}: ${item.lost}',
                        ),
                        trailing: Text(AppFormat.rupees(item.lossRupees)),
                      ),
                    if (report.items.length > 20)
                      ListTile(title: Text(strings.reportMoreInExport)),
                  ], strings),
                  _section(strings.reportTopItems, [
                    for (final item in report.items.take(10))
                      if (item.dispatched > 0)
                        ListTile(
                          dense: true,
                          title: Text(item.name),
                          trailing: Text('${item.dispatched} ${item.unit}'),
                        ),
                  ], strings),
                  _section(strings.reportTopCustomers, [
                    for (final row in report.customers.take(10))
                      ListTile(
                        dense: true,
                        title: Text(row.name),
                        subtitle: Text(
                          '${strings.reportBookingCount}: ${row.bookings}',
                        ),
                        trailing: Text(AppFormat.rupees(row.billedRupees)),
                      ),
                  ], strings),
                  _section(strings.reportCashReceived, [
                    for (final entry in report.paymentModes.entries)
                      ListTile(
                        dense: true,
                        title: Text(reportPaymentModeLabel(strings, entry.key)),
                        trailing: Text(AppFormat.rupees(entry.value)),
                      ),
                  ], strings),
                  _section(strings.bookings, [
                    for (final row in report.bookings.take(20))
                      ListTile(
                        dense: true,
                        title: Text(row.customer),
                        subtitle: Text(
                          '${row.date} · ${reportStatusLabel(strings, row.status)}',
                        ),
                        trailing: Text(AppFormat.rupees(row.billedRupees)),
                      ),
                    if (report.bookings.length > 20)
                      ListTile(title: Text(strings.reportMoreInExport)),
                  ], strings),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _metric(String title, String value, IconData icon) => SizedBox(
    width: 165,
    child: SummaryMetricCard(title: title, value: value, icon: icon),
  );

  Widget _section(String title, List<Widget> rows, AppLocalizations strings) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(strings.reportEmpty),
                )
              else
                ...rows,
            ],
          ),
        ),
      );
}
