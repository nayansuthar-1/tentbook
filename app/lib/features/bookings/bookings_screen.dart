import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../finance/finance_screen.dart';
import '../onboarding/license_controller.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_repository.dart';
import 'booking_item_repository.dart';
import 'booking_items_screen.dart';
import 'booking_repository.dart';
import '../dispatch/dispatch_screen.dart';
import '../returns/return_screen.dart';

String _dateKey(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

DateTime _date(String value) => DateTime.parse(value);

String bookingStatusLabel(AppLocalizations strings, String status) =>
    switch (status) {
      'draft' => strings.bookingDraft,
      'confirmed' => strings.bookingConfirmed,
      'dispatched' => strings.bookingDispatched,
      'returned' => strings.bookingReturned,
      'closed' => strings.bookingClosed,
      'cancelled' => strings.bookingCancelled,
      _ => status,
    };

String bookingEventLabel(AppLocalizations strings, String event) =>
    switch (event) {
      'wedding' => strings.bookingWedding,
      'mundan' => strings.bookingMundan,
      'feast' => strings.bookingFeast,
      _ => strings.bookingOther,
    };

Color _statusColor(BuildContext context, String status) => switch (status) {
  'confirmed' => Colors.green.shade700,
  'cancelled' => Theme.of(context).colorScheme.error,
  'draft' => Colors.orange.shade800,
  _ => Colors.blue.shade700,
};

Future<void> showBookingShortages(
  BuildContext context,
  List<BookingShortage> shortages,
) async {
  final strings = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(strings.bookingCannotConfirm),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.bookingShortageWarning),
          const SizedBox(height: 12),
          for (final shortage in shortages)
            Text(
              '${shortage.name}: ${strings.bookingShortBy} ${shortage.shortBy}',
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
      ],
    ),
  );
}

class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> {
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _monthView = true;
  String _query = '';
  String? _status;
  String? _streamShop;
  Stream<List<LocalBooking>>? _bookings;
  Stream<List<LocalCustomer>>? _customers;

  void _moveMonth(int offset) => setState(() {
    _month = DateTime(_month.year, _month.month + offset);
    _selected = _month;
  });

  void _moveDay(int offset) => setState(() {
    _selected = _selected.add(Duration(days: offset));
    _month = DateTime(_selected.year, _selected.month);
  });

  void _sync() {
    final license = ref.read(licenseControllerProvider);
    final snapshot = license.snapshot;
    if (license.online && snapshot != null) {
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

  Future<void> _openForm(
    LocalBooking? booking,
    List<LocalCustomer> customers,
  ) async {
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookingFormScreen(
          shopId: snapshot.shopId,
          booking: booking,
          customers: customers,
          selectedDate: _selected,
        ),
      ),
    );
    if (changed == true) _sync();
  }

  Future<void> _changeStatus(LocalBooking booking, String status) async {
    final strings = AppLocalizations.of(context);
    if (status == 'confirmed') {
      final shortages = await ref
          .read(bookingItemRepositoryProvider)
          .shortages(booking.shopId, booking.id);
      if (!mounted) return;
      if (shortages.isNotEmpty) {
        await showBookingShortages(context, shortages);
        return;
      }
    }
    String? reason;
    if (status == 'cancelled') {
      final controller = TextEditingController();
      try {
        reason = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(strings.bookingCancel),
            content: TextField(
              controller: controller,
              maxLength: 500,
              autofocus: true,
              decoration: InputDecoration(
                labelText: strings.bookingCancelReason,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.cancel),
              ),
              FilledButton(
                onPressed: () {
                  if (controller.text.trim().isNotEmpty) {
                    Navigator.pop(context, controller.text.trim());
                  }
                },
                child: Text(strings.bookingCancel),
              ),
            ],
          ),
        );
        if (reason == null) return;
      } finally {
        controller.dispose();
      }
    }
    try {
      await ref
          .read(bookingRepositoryProvider)
          .save(
            booking.shopId,
            BookingDraft(
              customerId: booking.customerId,
              eventType: booking.eventType,
              startDate: booking.eventStartDate,
              endDate: booking.eventEndDate,
              venue: booking.venue,
              deliveryAt: booking.deliveryAt,
              expectedReturnAt: booking.expectedReturnAt,
              notes: booking.notes,
              status: status,
              cancellationReason: reason,
            ),
            id: booking.id,
          );
      _sync();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingSaveFailed)));
      }
    }
  }

  Future<void> _openItems(LocalBooking booking) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => BookingItemsScreen(booking: booking)),
    );
    if (mounted) _sync();
  }

  Future<void> _openDispatch(LocalBooking booking) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DispatchScreen(booking: booking)),
    );
    if (changed == true && mounted) _sync();
  }

  Future<void> _openReturns(LocalBooking booking) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ReturnScreen(booking: booking)),
    );
    if (mounted) _sync();
  }

  Future<void> _openFinance(LocalBooking booking) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FinanceBookingScreen(bookingId: booking.id),
      ),
    );
    if (mounted) _sync();
  }

  Future<void> _delete(LocalBooking booking) async {
    final strings = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.bookingDelete),
        content: Text(strings.bookingDeleteHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.bookingDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(bookingRepositoryProvider)
          .softDelete(booking.shopId, booking.id);
      _sync();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingSaveFailed)));
      }
    }
  }

  Widget _calendar(List<LocalBooking> bookings, AppLocalizations strings) {
    final first = DateTime(_month.year, _month.month, 1);
    final firstWeekday = first.weekday - 1;
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final cells = ((firstWeekday + days + 6) ~/ 7) * 7;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: strings.bookingPreviousMonth,
                  onPressed: () => _moveMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    MaterialLocalizations.of(context).formatMonthYear(first),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: strings.bookingNextMonth,
                  onPressed: () => _moveMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
              children: [
                for (var weekday = 0; weekday < 7; weekday++)
                  Expanded(
                    child: Text(
                      MaterialLocalizations.of(
                        context,
                      ).narrowWeekdays[(weekday + 1) % 7],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var week = 0; week < cells ~/ 7; week++)
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final day = week * 7 + column - firstWeekday + 1;
                          if (day < 1 || day > days) {
                            return const SizedBox(height: 46);
                          }
                          final current = DateTime(
                            _month.year,
                            _month.month,
                            day,
                          );
                          final key = _dateKey(current);
                          final dayBookings = bookings
                              .where(
                                (booking) =>
                                    booking.eventStartDate.compareTo(key) <=
                                        0 &&
                                    booking.eventEndDate.compareTo(key) >= 0,
                              )
                              .toList();
                          final count = dayBookings.length;
                          final selected = DateUtils.isSameDay(
                            current,
                            _selected,
                          );
                          return Semantics(
                            label: '$day, $count ${strings.bookings}',
                            child: InkWell(
                              onTap: () => setState(() => _selected = current),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 46,
                                margin: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: selected ? AppColors.orange : null,
                                  borderRadius: BorderRadius.circular(24),
                                  border:
                                      DateUtils.isSameDay(
                                        current,
                                        DateTime.now(),
                                      )
                                      ? Border.all(
                                          color: theme.colorScheme.primary,
                                        )
                                      : null,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$day',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: selected
                                                ? Colors.white
                                                : AppColors.ink,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                          ),
                                    ),
                                    if (count > 0)
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          for (final status
                                              in dayBookings
                                                  .map(
                                                    (booking) => booking.status,
                                                  )
                                                  .toSet()
                                                  .take(3))
                                            Container(
                                              width: 5,
                                              height: 5,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: _statusColor(
                                                  context,
                                                  status,
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final shopId = license.snapshot?.shopId;
    if (shopId == null) return const SizedBox.shrink();
    if (_streamShop != shopId) {
      _streamShop = shopId;
      final repository = ref.read(bookingRepositoryProvider);
      _bookings = repository.watchBookings(shopId);
      _customers = repository.watchCustomers(shopId);
    }
    final writable = license.canWriteAt(DateTime.now().toUtc());
    return StreamBuilder<List<LocalCustomer>>(
      stream: _customers,
      builder: (context, customerSnapshot) => StreamBuilder<List<LocalBooking>>(
        stream: _bookings,
        builder: (context, bookingSnapshot) {
          if (!customerSnapshot.hasData || !bookingSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final customers = customerSnapshot.data!;
          final all = bookingSnapshot.data!;
          final names = {
            for (final customer in customers) customer.id: customer.name,
          };
          final dayKey = _dateKey(_selected);
          final shown = all.where((booking) {
            final matchesDate =
                booking.eventStartDate.compareTo(dayKey) <= 0 &&
                booking.eventEndDate.compareTo(dayKey) >= 0;
            final matchesStatus = _status == null || booking.status == _status;
            final query = _query.trim().toLowerCase();
            final matchesQuery =
                query.isEmpty ||
                (names[booking.customerId] ?? '').toLowerCase().contains(
                  query,
                ) ||
                (booking.venue ?? '').toLowerCase().contains(query);
            return matchesDate && matchesStatus && matchesQuery;
          }).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.bookings,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  IconButton.filled(
                    tooltip: strings.newBooking,
                    onPressed: writable
                        ? () => _openForm(null, customers)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ChoiceChip(
                    label: Text(strings.bookingMonthView),
                    selected: _monthView,
                    onSelected: (_) => setState(() => _monthView = true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(strings.bookingDayView),
                    selected: !_monthView,
                    onSelected: (_) => setState(() => _monthView = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_monthView)
                _calendar(all, strings)
              else
                Card(
                  child: ListTile(
                    leading: IconButton(
                      tooltip: strings.bookingPreviousDay,
                      onPressed: () => _moveDay(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    title: Text(
                      MaterialLocalizations.of(
                        context,
                      ).formatMediumDate(_selected),
                      textAlign: TextAlign.center,
                    ),
                    trailing: IconButton(
                      tooltip: strings.bookingNextDay,
                      onPressed: () => _moveDay(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                MaterialLocalizations.of(context).formatMediumDate(_selected),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        labelText: strings.bookingSearch,
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String?>(
                      initialValue: _status,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: strings.bookingStatus,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(
                            strings.bookingAllStatuses,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        for (final status in [
                          'draft',
                          'confirmed',
                          'cancelled',
                          'dispatched',
                          'returned',
                          'closed',
                        ])
                          DropdownMenuItem(
                            value: status,
                            child: Text(bookingStatusLabel(strings, status)),
                          ),
                      ],
                      onChanged: (value) => setState(() => _status = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Text(strings.noBookings),
                  ),
                )
              else
                for (final booking in shown)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TentDateBadge(
                                date: DateTime.parse(booking.eventStartDate),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      names[booking.customerId] ??
                                          strings.bookingCustomer,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    Text(
                                      '${bookingEventLabel(strings, booking.eventType)} · ${booking.venue ?? booking.eventEndDate}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              TentStatusPill(
                                label: bookingStatusLabel(
                                  strings,
                                  booking.status,
                                ),
                                tone: switch (booking.status) {
                                  'confirmed' ||
                                  'returned' ||
                                  'closed' => TentStatusTone.green,
                                  'cancelled' => TentStatusTone.red,
                                  'draft' => TentStatusTone.orange,
                                  _ => TentStatusTone.neutral,
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (booking.cancellationReason != null)
                            Text(
                              '${strings.bookingCancelReason}: ${booking.cancellationReason}',
                            ),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: () => _openItems(booking),
                                icon: const Icon(Icons.inventory_2_outlined),
                                label: Text(
                                  writable &&
                                          [
                                            'draft',
                                            'confirmed',
                                          ].contains(booking.status)
                                      ? strings.bookingAddItems
                                      : strings.bookingItems,
                                ),
                              ),
                              if (booking.status == 'dispatched' ||
                                  (writable && booking.status == 'confirmed'))
                                TextButton.icon(
                                  onPressed: () => _openDispatch(booking),
                                  icon: const Icon(
                                    Icons.local_shipping_outlined,
                                  ),
                                  label: Text(
                                    booking.status == 'dispatched'
                                        ? strings.dispatchDetails
                                        : strings.dispatchChecklist,
                                  ),
                                ),
                              if (booking.status == 'dispatched' ||
                                  booking.status == 'returned')
                                TextButton.icon(
                                  onPressed: () => _openReturns(booking),
                                  icon: const Icon(
                                    Icons.assignment_return_outlined,
                                  ),
                                  label: Text(strings.returnLog),
                                ),
                              TextButton.icon(
                                onPressed: () => _openFinance(booking),
                                icon: const Icon(Icons.receipt_long_outlined),
                                label: Text(strings.financeDetails),
                              ),
                              if (writable &&
                                  [
                                    'draft',
                                    'confirmed',
                                  ].contains(booking.status))
                                TextButton.icon(
                                  onPressed: () =>
                                      _openForm(booking, customers),
                                  icon: const Icon(Icons.edit_outlined),
                                  label: Text(strings.bookingEdit),
                                ),
                              if (writable && booking.status == 'draft')
                                TextButton(
                                  onPressed: () =>
                                      _changeStatus(booking, 'confirmed'),
                                  child: Text(strings.bookingConfirm),
                                ),
                              if (writable &&
                                  [
                                    'draft',
                                    'confirmed',
                                  ].contains(booking.status))
                                TextButton(
                                  onPressed: () =>
                                      _changeStatus(booking, 'cancelled'),
                                  child: Text(strings.bookingCancel),
                                ),
                              if (writable &&
                                  [
                                    'draft',
                                    'confirmed',
                                    'cancelled',
                                  ].contains(booking.status))
                                TextButton(
                                  onPressed: () => _delete(booking),
                                  child: Text(strings.bookingDelete),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class BookingFormScreen extends ConsumerStatefulWidget {
  const BookingFormScreen({
    super.key,
    required this.shopId,
    required this.customers,
    required this.selectedDate,
    this.booking,
  });
  final String shopId;
  final List<LocalCustomer> customers;
  final DateTime selectedDate;
  final LocalBooking? booking;

  @override
  ConsumerState<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends ConsumerState<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _venue;
  late final TextEditingController _notes;
  String? _customerId;
  String _eventType = 'wedding';
  late DateTime _start;
  late DateTime _end;
  DateTime? _delivery;
  DateTime? _return;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final booking = widget.booking;
    _customerId = booking?.customerId;
    _eventType = booking?.eventType ?? 'wedding';
    _start = booking == null
        ? widget.selectedDate
        : _date(booking.eventStartDate);
    _end = booking == null ? widget.selectedDate : _date(booking.eventEndDate);
    _delivery = booking?.deliveryAt?.toLocal();
    _return = booking?.expectedReturnAt?.toLocal();
    _name = TextEditingController();
    _phone = TextEditingController();
    _address = TextEditingController();
    _venue = TextEditingController(text: booking?.venue);
    _notes = TextEditingController(text: booking?.notes);
  }

  @override
  void dispose() {
    for (final controller in [_name, _phone, _address, _venue, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _chooseDate({required bool start}) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: start ? _start : _end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (chosen == null) return;
    setState(() {
      if (start) {
        _start = chosen;
        if (_end.isBefore(chosen)) _end = chosen;
      } else {
        _end = chosen;
      }
    });
  }

  Future<void> _chooseTime({required bool delivery}) async {
    final initial = delivery ? _delivery : _return;
    final day = await showDatePicker(
      context: context,
      initialDate: initial ?? (delivery ? _start : _end),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: initial == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    setState(() {
      final value = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      if (delivery) {
        _delivery = value;
      } else {
        _return = value;
      }
    });
  }

  Future<void> _save() async {
    final strings = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_end.isBefore(_start) ||
        (_delivery != null &&
            _return != null &&
            _return!.isBefore(_delivery!))) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.bookingInvalidDates)));
      return;
    }
    final existing = widget.booking;
    if (existing != null && existing.status == 'confirmed') {
      final shortages = await ref
          .read(bookingItemRepositoryProvider)
          .shortagesForDates(
            widget.shopId,
            existing.id,
            _dateKey(_start),
            _dateKey(_end),
          );
      if (!mounted) return;
      if (shortages.isNotEmpty) {
        await showBookingShortages(context, shortages);
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final customerId =
          _customerId ??
          await ref
              .read(syncRepositoryProvider)
              .saveCustomer(
                widget.shopId,
                name: _name.text,
                phone: _phone.text.trim().isEmpty ? null : _phone.text,
                address: _address.text.trim().isEmpty ? null : _address.text,
              );
      await ref
          .read(bookingRepositoryProvider)
          .save(
            widget.shopId,
            BookingDraft(
              customerId: customerId,
              eventType: _eventType,
              startDate: _dateKey(_start),
              endDate: _dateKey(_end),
              venue: _venue.text,
              notes: _notes.text,
              deliveryAt: _delivery,
              expectedReturnAt: _return,
              status: widget.booking?.status ?? 'draft',
            ),
            id: widget.booking?.id,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final writable = ref
        .watch(licenseControllerProvider)
        .canWriteAt(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.booking == null ? strings.newBooking : strings.bookingEdit,
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _formLabel(context, strings.bookingCustomer),
                DropdownButtonFormField<String?>(
                  initialValue: widget.customers.any((c) => c.id == _customerId)
                      ? _customerId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(strings.bookingNewCustomer),
                    ),
                    for (final customer in widget.customers)
                      DropdownMenuItem(
                        value: customer.id,
                        child: Text(
                          customer.phone == null
                              ? customer.name
                              : '${customer.name} · ${customer.phone}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _customerId = value),
                ),
                if (_customerId == null) ...[
                  const SizedBox(height: 12),
                  _formLabel(context, strings.bookingCustomerName),
                  TextFormField(
                    controller: _name,
                    maxLength: 160,
                    decoration: const InputDecoration(),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? strings.requiredField
                        : null,
                  ),
                  _formLabel(context, strings.phoneNumber),
                  TextFormField(
                    controller: _phone,
                    maxLength: 20,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return null;
                      final digits = text.replaceAll(RegExp(r'\D'), '');
                      return digits.length < 7 || digits.length > 15
                          ? strings.phoneValidation
                          : null;
                    },
                  ),
                  _formLabel(context, strings.address),
                  TextFormField(
                    controller: _address,
                    maxLength: 500,
                    decoration: const InputDecoration(),
                  ),
                ],
                const SizedBox(height: 12),
                _formLabel(context, strings.bookingEventType),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final event in ['wedding', 'mundan', 'feast', 'other'])
                      ChoiceChip(
                        label: Text(bookingEventLabel(strings, event)),
                        selected: _eventType == event,
                        onSelected: (_) => setState(() => _eventType = event),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _formLabel(context, strings.bookingVenue),
                TextFormField(
                  controller: _venue,
                  maxLength: 500,
                  decoration: const InputDecoration(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _chooseDate(start: true),
                      icon: const Icon(Icons.event),
                      label: Text(
                        '${strings.bookingStart}: ${_dateKey(_start)}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _chooseDate(start: false),
                      icon: const Icon(Icons.event),
                      label: Text('${strings.bookingEnd}: ${_dateKey(_end)}'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _chooseTime(delivery: true),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: Text(
                        _delivery == null
                            ? strings.bookingDelivery
                            : '${strings.bookingDelivery}: ${MaterialLocalizations.of(context).formatMediumDate(_delivery!)} '
                                  '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_delivery!))}',
                      ),
                    ),
                    if (_delivery != null)
                      IconButton(
                        tooltip: strings.bookingClearDelivery,
                        onPressed: () => setState(() => _delivery = null),
                        icon: const Icon(Icons.close),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _chooseTime(delivery: false),
                      icon: const Icon(Icons.assignment_return_outlined),
                      label: Text(
                        _return == null
                            ? strings.bookingExpectedReturn
                            : '${strings.bookingExpectedReturn}: ${MaterialLocalizations.of(context).formatMediumDate(_return!)} '
                                  '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_return!))}',
                      ),
                    ),
                    if (_return != null)
                      IconButton(
                        tooltip: strings.bookingClearReturn,
                        onPressed: () => setState(() => _return = null),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _formLabel(context, strings.bookingNotes),
                TextFormField(
                  controller: _notes,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saving || !writable ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(strings.bookingSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _formLabel(BuildContext context, String label) => Padding(
  padding: const EdgeInsets.only(bottom: 6),
  child: Text(
    label,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: AppColors.ink,
      fontWeight: FontWeight.w600,
    ),
  ),
);
