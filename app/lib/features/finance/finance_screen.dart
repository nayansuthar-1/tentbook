import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../bookings/booking_repository.dart';
import '../onboarding/license_controller.dart';
import '../sync/sync_controller.dart';
import 'finance_repository.dart';
import 'invoice_document.dart';
import 'due_notifications.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});
  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

Widget _billRow(
  BuildContext context,
  String label,
  String value, {
  bool strong = false,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: strong
              ? Theme.of(context).textTheme.titleMedium
              : Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      Text(
        value,
        style: strong
            ? Theme.of(context).textTheme.titleLarge
            : Theme.of(context).textTheme.bodyMedium,
      ),
    ],
  ),
);

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  bool unpaidOnly = true;
  String search = '';

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final shopId = ref.watch(licenseControllerProvider).snapshot?.shopId;
    if (shopId == null) return const SizedBox.shrink();
    return StreamBuilder<List<LocalBooking>>(
      stream: ref.read(bookingRepositoryProvider).watchBookings(shopId),
      builder: (context, bookingsSnapshot) => StreamBuilder<List<LocalCustomer>>(
        stream: ref.read(bookingRepositoryProvider).watchCustomers(shopId),
        builder: (context, customersSnapshot) {
          final bookings = bookingsSnapshot.data ?? [];
          final names = {
            for (final c in customersSnapshot.data ?? <LocalCustomer>[])
              c.id: c.name,
          };
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                strings.financeTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: strings.bookingSearch,
                ),
                onChanged: (value) =>
                    setState(() => search = value.toLowerCase()),
              ),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(strings.financeFilterDue),
                    selected: unpaidOnly,
                    onSelected: (_) => setState(() => unpaidOnly = true),
                  ),
                  ChoiceChip(
                    label: Text(strings.financeFilterAll),
                    selected: !unpaidOnly,
                    onSelected: (_) => setState(() => unpaidOnly = false),
                  ),
                ],
              ),
              FutureBuilder<List<BookingStatement>>(
                future: Future.wait(
                  bookings
                      .where((b) => b.status != 'cancelled')
                      .map(
                        (b) => ref
                            .read(financeRepositoryProvider)
                            .statement(shopId, b.id),
                      ),
                ),
                builder: (context, result) {
                  if (!result.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final bills =
                      result.data!
                          .where(
                            (bill) =>
                                (!unpaidOnly || bill.dueRupees > 0) &&
                                ('${names[bill.booking.customerId] ?? ''} ${bill.booking.venue ?? ''}')
                                    .toLowerCase()
                                    .contains(search),
                          )
                          .toList()
                        ..sort((a, b) {
                          final date = (a.booking.dueDate ?? '9999-12-31')
                              .compareTo(b.booking.dueDate ?? '9999-12-31');
                          return date != 0
                              ? date
                              : b.dueRupees.compareTo(a.dueRupees);
                        });
                  final totalDue = result.data!.fold<int>(
                    0,
                    (sum, bill) => sum + bill.dueRupees,
                  );
                  return Column(
                    children: [
                      Card(
                        color: AppColors.orangeTint,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Text(
                                strings.financeDue,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                InvoiceDocument.money(totalDue),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(color: AppColors.orange),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (bills.isEmpty) Text(strings.noMoney),
                      for (final bill in bills)
                        Card(
                          child: ListTile(
                            title: Text(
                              names[bill.booking.customerId] ??
                                  strings.bookingCustomer,
                            ),
                            subtitle: Text(
                              '${bill.booking.dueDate ?? bill.booking.eventStartDate} · '
                              '${_status(strings, bill.statusAt(DateTime.now()))}',
                            ),
                            trailing: Text(
                              InvoiceDocument.money(bill.dueRupees),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FinanceBookingScreen(
                                    bookingId: bill.booking.id,
                                  ),
                                ),
                              );
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

String _status(AppLocalizations strings, String status) => switch (status) {
  'paid' => strings.financePaidStatus,
  'partial' => strings.financePartial,
  'overdue' => strings.financeOverdue,
  _ => strings.financePending,
};

String _paymentKind(AppLocalizations strings, String kind) => switch (kind) {
  'advance' => strings.financeAdvance,
  'deposit' => strings.financeDeposit,
  'partial' => strings.financePartialPayment,
  _ => strings.financeFinalPayment,
};

String _paymentMode(AppLocalizations strings, String mode) => switch (mode) {
  'cash' => strings.financeCash,
  'upi' => strings.financeUpi,
  _ => strings.financeBank,
};

class FinanceBookingScreen extends ConsumerStatefulWidget {
  const FinanceBookingScreen({super.key, required this.bookingId});
  final String bookingId;
  @override
  ConsumerState<FinanceBookingScreen> createState() =>
      _FinanceBookingScreenState();
}

class _FinanceBookingScreenState extends ConsumerState<FinanceBookingScreen> {
  final extras = TextEditingController();
  final discount = TextEditingController();
  final gstRate = TextEditingController();
  bool gst = false;
  DateTime? dueDate;
  bool loaded = false;
  int revision = 0;

  @override
  void dispose() {
    extras.dispose();
    discount.dispose();
    gstRate.dispose();
    super.dispose();
  }

  void _refresh() => setState(() => revision++);

  void _sync() {
    final license = ref.read(licenseControllerProvider);
    final snapshot = license.snapshot;
    if (snapshot != null && license.online) {
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: snapshot.shopId,
              key: snapshot.licenseKey,
              deviceId: snapshot.deviceId,
            ),
      );
    }
  }

  void _reminders(String shopId) {
    unawaited(
      ref
          .read(dueNotificationsProvider)
          .refresh(shopId, AppLocalizations.of(context))
          .catchError((Object _) {}),
    );
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _save(String shopId) async {
    final strings = AppLocalizations.of(context);
    final extraValue = int.tryParse(extras.text);
    final discountValue = int.tryParse(discount.text);
    final rate = double.tryParse(gstRate.text);
    if (extraValue == null ||
        discountValue == null ||
        rate == null ||
        rate < 0 ||
        rate > 100 ||
        (rate * 100).roundToDouble() != rate * 100) {
      _notice(strings.financeFailed);
      return;
    }
    try {
      await ref
          .read(financeRepositoryProvider)
          .saveCharges(
            shopId,
            widget.bookingId,
            extras: extraValue,
            discount: discountValue,
            gstEnabled: gst,
            gstBasisPoints: (rate * 100).round(),
            dueDate: dueDate?.toIso8601String().substring(0, 10),
          );
      _refresh();
      _sync();
      _reminders(shopId);
      _notice(strings.financeSaved);
    } catch (_) {
      _notice(strings.financeFailed);
    }
  }

  Future<void> _addPayment(String shopId) async {
    final strings = AppLocalizations.of(context);
    final amount = TextEditingController();
    final note = TextEditingController();
    var kind = 'advance';
    var mode = 'cash';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(strings.financeAddPayment),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.financeAmount),
                ),
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  decoration: InputDecoration(labelText: strings.financeKind),
                  items: ['advance', 'deposit', 'partial', 'final']
                      .map(
                        (v) => DropdownMenuItem(
                          value: v,
                          child: Text(_paymentKind(strings, v)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialog(() => kind = v ?? kind),
                ),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: InputDecoration(labelText: strings.financeMode),
                  items: ['cash', 'upi', 'bank']
                      .map(
                        (v) => DropdownMenuItem(
                          value: v,
                          child: Text(_paymentMode(strings, v)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialog(() => mode = v ?? mode),
                ),
                TextField(
                  controller: note,
                  decoration: InputDecoration(labelText: strings.financeNote),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.financeSave),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      try {
        await ref
            .read(financeRepositoryProvider)
            .addPayment(
              shopId,
              widget.bookingId,
              kind: kind,
              amountRupees: int.parse(amount.text),
              mode: mode,
              paidAt: DateTime.now(),
              note: note.text,
            );
        _refresh();
        _sync();
        _reminders(shopId);
        _notice(strings.financeSaved);
      } catch (_) {
        _notice(strings.financeFailed);
      }
    }
    amount.dispose();
    note.dispose();
  }

  Future<void> _issue(String shopId) async {
    final strings = AppLocalizations.of(context);
    try {
      await ref
          .read(financeRepositoryProvider)
          .issueInvoice(
            shopId,
            widget.bookingId,
            languageCode: Localizations.localeOf(context).languageCode,
          );
      _refresh();
      _sync();
      _notice(strings.financeSaved);
    } catch (_) {
      _notice(strings.financeFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final shopId = license.snapshot?.shopId;
    if (shopId == null) {
      return const Scaffold();
    }
    final writable = license.canWriteAt(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(title: Text(strings.financeDetails)),
      body: FutureBuilder<BookingStatement>(
        key: ValueKey(revision),
        future: ref
            .read(financeRepositoryProvider)
            .statement(shopId, widget.bookingId),
        builder: (context, billSnapshot) {
          final bill = billSnapshot.data;
          if (bill == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!loaded) {
            extras.text = bill.booking.extraChargesRupees.toString();
            discount.text = bill.booking.discountRupees.toString();
            gstRate.text = (bill.booking.gstBasisPoints / 100).toString();
            gst = bill.booking.gstEnabled;
            dueDate = bill.booking.dueDate == null
                ? null
                : DateTime.parse(bill.booking.dueDate!);
            loaded = true;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.financeDetails,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      _billRow(
                        context,
                        strings.financeItems,
                        InvoiceDocument.money(bill.itemsRupees),
                      ),
                      _billRow(
                        context,
                        strings.financeLoss,
                        InvoiceDocument.money(bill.lossRupees),
                      ),
                      const Divider(height: 24),
                      _billRow(
                        context,
                        strings.financeTax,
                        InvoiceDocument.money(bill.taxRupees),
                      ),
                      _billRow(
                        context,
                        strings.financeTotal,
                        InvoiceDocument.money(bill.grandTotalRupees),
                        strong: true,
                      ),
                      _billRow(
                        context,
                        strings.financePaid,
                        InvoiceDocument.money(bill.paidRupees),
                      ),
                      _billRow(
                        context,
                        strings.financeDue,
                        InvoiceDocument.money(bill.dueRupees),
                        strong: true,
                      ),
                      const SizedBox(height: 6),
                      Text(_status(strings, bill.statusAt(DateTime.now()))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: extras,
                enabled: writable,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: strings.financeExtras),
              ),
              TextField(
                controller: discount,
                enabled: writable,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: strings.financeDiscount),
              ),
              SwitchListTile(
                title: Text(strings.financeGst),
                value: gst,
                onChanged: writable ? (v) => setState(() => gst = v) : null,
              ),
              if (gst)
                TextField(
                  controller: gstRate,
                  enabled: writable,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: strings.financeGstRate,
                  ),
                ),
              ListTile(
                title: Text(strings.financeDueDate),
                subtitle: Text(
                  dueDate?.toIso8601String().substring(0, 10) ?? '—',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: writable
                    ? () async {
                        final picked = await showDatePicker(
                          context: context,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                          initialDate: dueDate ?? DateTime.now(),
                        );
                        if (picked != null) setState(() => dueDate = picked);
                      }
                    : null,
              ),
              if (writable)
                FilledButton(
                  onPressed: () => _save(shopId),
                  child: Text(strings.financeSave),
                ),
              const SizedBox(height: 12),
              if (writable)
                OutlinedButton.icon(
                  onPressed: () => _addPayment(shopId),
                  icon: const Icon(Icons.add),
                  label: Text(strings.financeAddPayment),
                ),
              for (final payment in bill.payments)
                ListTile(
                  title: Text(
                    '${_paymentKind(strings, payment.kind)} · ${InvoiceDocument.money(payment.amountRupees)}',
                  ),
                  subtitle: Text(
                    '${_paymentMode(strings, payment.mode)} · ${payment.paidAt.toLocal().toString().substring(0, 16)}',
                  ),
                ),
              const Divider(),
              Text(
                strings.financeInvoices,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(strings.financeSnapshotHint),
              if (writable)
                FilledButton.icon(
                  onPressed: () => _issue(shopId),
                  icon: const Icon(Icons.receipt_long),
                  label: Text(strings.financeInvoice),
                ),
              FutureBuilder<List<LocalInvoice>>(
                future: ref
                    .read(financeRepositoryProvider)
                    .invoices(shopId, widget.bookingId),
                builder: (context, result) => Column(
                  children: [
                    for (final invoice in result.data ?? <LocalInvoice>[])
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              ListTile(
                                title: Text(invoice.invoiceNumber),
                                subtitle: Text(
                                  '${strings.financeTotal}: ${InvoiceDocument.money(invoice.grandTotalRupees)}',
                                ),
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        InvoiceDocument.printInvoice(
                                          invoice,
                                        ).catchError(
                                          (Object _) =>
                                              _notice(strings.financeFailed),
                                        ),
                                    child: Text(strings.financePrintA4),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        InvoiceDocument.printInvoice(
                                          invoice,
                                          receipt: true,
                                        ).catchError(
                                          (Object _) =>
                                              _notice(strings.financeFailed),
                                        ),
                                    child: Text(strings.financePrintReceipt),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        InvoiceDocument.shareInvoice(
                                          invoice,
                                        ).catchError(
                                          (Object _) =>
                                              _notice(strings.financeFailed),
                                        ),
                                    child: Text(strings.financeShare),
                                  ),
                                  if (bill.dueRupees > 0)
                                    TextButton(
                                      onPressed: () =>
                                          InvoiceDocument.remind(
                                            invoice,
                                            currentDueRupees: bill.dueRupees,
                                            currentDueDate:
                                                bill.booking.dueDate,
                                          ).catchError(
                                            (Object _) =>
                                                _notice(strings.financeNoPhone),
                                          ),
                                      child: Text(strings.financeRemind),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
