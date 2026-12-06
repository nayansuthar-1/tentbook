import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../profile/profile_repository.dart';
import 'return_repository.dart';

class ReturnScreen extends ConsumerStatefulWidget {
  const ReturnScreen({super.key, required this.booking});
  final LocalBooking booking;

  @override
  ConsumerState<ReturnScreen> createState() => _ReturnScreenState();
}

class _ReturnData {
  const _ReturnData(this.balances, this.names, this.records, this.history);
  final List<ReturnBalance> balances;
  final Map<String, String> names;
  final List<LocalReturnRecord> records;
  final Map<String, List<LocalReturnLine>> history;
}

class _ReturnScreenState extends ConsumerState<ReturnScreen> {
  late Future<_ReturnData> _data;
  final _notes = TextEditingController();
  final _values = <String, Map<String, String>>{};
  final _modes = <String, String>{};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<_ReturnData> _load() async {
    final shopId = widget.booking.shopId;
    final bookingId = widget.booking.id;
    final repository = ref.read(returnRepositoryProvider);
    final database = ref.read(appDatabaseProvider);
    final balances = await repository.balances(shopId, bookingId);
    final booked =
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
    final catalogNames = {for (final item in catalog) item.id: item.name};
    final names = <String, String>{
      for (final line in booked)
        line.id: line.oneOffName ?? catalogNames[line.itemId] ?? line.unit,
    };
    final records = await repository.records(shopId, bookingId);
    final history = <String, List<LocalReturnLine>>{};
    for (final record in records) {
      history[record.id] = await repository.lines(shopId, record.id);
    }
    return _ReturnData(balances, names, records, history);
  }

  int? _number(String id, String field) =>
      int.tryParse(_values[id]?[field] ?? '0');

  int? _preview(ReturnBalance balance) {
    final id = balance.bookingItemId;
    final returned = _number(id, 'returned');
    final damaged = _number(id, 'damaged');
    final lost = _number(id, 'lost');
    final mode = _modes[id] ?? 'automatic';
    if (returned == null ||
        damaged == null ||
        lost == null ||
        damaged > returned ||
        returned + lost > balance.remaining) {
      return null;
    }
    final override = mode == 'override'
        ? int.tryParse(_values[id]?['override'] ?? '')
        : null;
    if (mode == 'override' && override == null) return null;
    return returnCharge(
      ReturnCount(
        id,
        returned,
        damaged,
        lost,
        overrideRupees: override,
        waived: mode == 'waived',
      ),
      balance.lossChargeRupees,
    );
  }

  Future<void> _save(_ReturnData data) async {
    final strings = AppLocalizations.of(context);
    final counts = <ReturnCount>[];
    for (final balance in data.balances.where((b) => b.remaining > 0)) {
      final returned = _number(balance.bookingItemId, 'returned');
      final damaged = _number(balance.bookingItemId, 'damaged');
      final lost = _number(balance.bookingItemId, 'lost');
      final mode = _modes[balance.bookingItemId] ?? 'automatic';
      final override = mode == 'override'
          ? int.tryParse(_values[balance.bookingItemId]?['override'] ?? '')
          : null;
      if (returned == null ||
          damaged == null ||
          lost == null ||
          returned < 0 ||
          damaged < 0 ||
          lost < 0 ||
          damaged > returned ||
          returned + lost > balance.remaining ||
          (mode == 'override' && (override == null || override < 0))) {
        _message(strings.returnInvalidCount);
        return;
      }
      if (returned + lost > 0) {
        counts.add(
          ReturnCount(
            balance.bookingItemId,
            returned,
            damaged,
            lost,
            overrideRupees: override,
            waived: mode == 'waived',
          ),
        );
      }
    }
    if (counts.isEmpty) {
      _message(strings.returnNeedItems);
      return;
    }
    if (counts.any((c) => c.overrideRupees != null || c.waived) &&
        _notes.text.trim().isEmpty) {
      _message(strings.returnReasonRequired);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(returnRepositoryProvider)
          .add(
            widget.booking.shopId,
            widget.booking.id,
            counts: counts,
            notes: _notes.text,
            canWrite: ref
                .read(licenseControllerProvider)
                .canWriteAt(DateTime.now().toUtc()),
          );
      if (!mounted) return;
      _notes.clear();
      _values.clear();
      _modes.clear();
      setState(() => _data = _load());
      _message(strings.returnSaved);
    } catch (_) {
      if (mounted) _message(strings.returnFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Widget _countField(String id, String field, String label, bool enabled) {
    return SizedBox(
      width: 100,
      child: TextFormField(
        key: ValueKey('$id:$field'),
        initialValue: '0',
        enabled: enabled,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label),
        onChanged: (value) =>
            setState(() => _values.putIfAbsent(id, () => {})[field] = value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final writable = ref
        .watch(licenseControllerProvider)
        .canWriteAt(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(title: Text(strings.returnLog)),
      body: FutureBuilder<_ReturnData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(strings.returnFailed));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          final canAdd = writable && data.balances.any((b) => b.remaining > 0);
          final rates = {
            for (final b in data.balances) b.bookingItemId: b.lossChargeRupees,
          };
          var totalCharge = 0;
          for (final lines in data.history.values) {
            for (final line in lines) {
              totalCharge += returnCharge(
                ReturnCount(
                  line.bookingItemId,
                  line.returnedQuantity,
                  line.damagedQuantity,
                  line.lostQuantity,
                  overrideRupees: line.chargeOverrideRupees,
                  waived: line.chargeWaived,
                ),
                rates[line.bookingItemId] ?? 0,
              );
            }
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: AppColors.redSoft,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.booking.venue ??
                                widget.booking.eventStartDate,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            strings.returnLossTotal,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            AppFormat.rupees(totalCharge),
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(color: AppColors.red),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    strings.returnRemainingHint,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  for (final balance in data.balances)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.names[balance.bookingItemId] ??
                                  strings.bookingItems,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${strings.dispatchCount}: ${balance.dispatched}  '
                              '${strings.returnAccounted}: ${balance.returned + balance.lost}  '
                              '${strings.returnRemaining}: ${balance.remaining}',
                            ),
                            if (balance.remaining > 0 && canAdd) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _countField(
                                    balance.bookingItemId,
                                    'returned',
                                    strings.returnReturned,
                                    canAdd,
                                  ),
                                  _countField(
                                    balance.bookingItemId,
                                    'damaged',
                                    strings.returnDamaged,
                                    canAdd,
                                  ),
                                  _countField(
                                    balance.bookingItemId,
                                    'lost',
                                    strings.returnLost,
                                    canAdd,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue:
                                    _modes[balance.bookingItemId] ??
                                    'automatic',
                                decoration: InputDecoration(
                                  labelText: strings.returnCharge,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'automatic',
                                    child: Text(
                                      '${strings.returnAutomatic} '
                                      '(${AppFormat.rupees(balance.lossChargeRupees)})',
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'override',
                                    child: Text(strings.returnOverride),
                                  ),
                                  DropdownMenuItem(
                                    value: 'waived',
                                    child: Text(strings.returnWaive),
                                  ),
                                ],
                                onChanged: (value) => setState(
                                  () => _modes[balance.bookingItemId] =
                                      value ?? 'automatic',
                                ),
                              ),
                              if (_modes[balance.bookingItemId] == 'override')
                                TextFormField(
                                  key: ValueKey(
                                    '${balance.bookingItemId}:override',
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    labelText: strings.returnOverrideRupees,
                                  ),
                                  onChanged: (value) => setState(
                                    () => _values.putIfAbsent(
                                      balance.bookingItemId,
                                      () => {},
                                    )['override'] = value,
                                  ),
                                ),
                              Text(
                                '${strings.returnCharge}: '
                                '${_preview(balance) == null ? '—' : AppFormat.rupees(_preview(balance)!)}',
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (canAdd) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notes,
                      maxLength: 2000,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: strings.returnNotes,
                        helperText: strings.returnReasonHint,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _saving ? null : () => _save(data),
                      icon: const Icon(Icons.assignment_turned_in_outlined),
                      label: Text(strings.returnSave),
                    ),
                  ],
                  if (data.balances.isNotEmpty &&
                      !canAdd &&
                      data.balances.every((b) => b.remaining == 0))
                    Text(strings.returnReconciled),
                  const SizedBox(height: 24),
                  Text(
                    strings.returnHistory,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final record in data.records)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${record.staffName} · ${record.returnedAt.toLocal()}',
                            ),
                            if (record.notes != null) Text(record.notes!),
                            for (final line
                                in data.history[record.id] ??
                                    <LocalReturnLine>[])
                              Text(
                                '${data.names[line.bookingItemId] ?? strings.bookingItems}: '
                                '${strings.returnReturned} ${line.returnedQuantity}, '
                                '${strings.returnDamaged} ${line.damagedQuantity}, '
                                '${strings.returnLost} ${line.lostQuantity} · '
                                '${AppFormat.rupees(returnCharge(ReturnCount(line.bookingItemId, line.returnedQuantity, line.damagedQuantity, line.lostQuantity, overrideRupees: line.chargeOverrideRupees, waived: line.chargeWaived), rates[line.bookingItemId] ?? 0))}',
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
