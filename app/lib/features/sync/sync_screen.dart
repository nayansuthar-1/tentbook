import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_format.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../items/catalog_repository.dart';
import '../bookings/booking_repository.dart';
import '../bookings/booking_item_repository.dart';
import '../dispatch/dispatch_repository.dart';
import '../returns/return_repository.dart';
import '../finance/finance_repository.dart';
import '../../core/database/app_database.dart';
import 'backup_service.dart';
import 'sync_controller.dart';
import 'sync_repository.dart';

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  SyncCounts? _counts;
  List<PendingCustomer> _conflicts = [];
  List<PendingItem> _itemConflicts = [];
  List<PendingBooking> _bookingConflicts = [];
  List<PendingBookingItem> _bookingItemConflicts = [];
  List<PendingDispatch> _dispatchConflicts = [];
  List<PendingReturn> _returnConflicts = [];
  List<SyncOutboxData> _financeConflicts = [];
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final shopId = ref.read(licenseControllerProvider).snapshot?.shopId;
    if (shopId == null) return;
    final repository = ref.read(syncRepositoryProvider);
    final counts = await repository.counts(shopId);
    final conflicts = await repository.conflicts(shopId);
    final itemConflicts = await ref
        .read(catalogRepositoryProvider)
        .conflicts(shopId);
    final bookingConflicts = await ref
        .read(bookingRepositoryProvider)
        .conflicts(shopId);
    final bookingItemConflicts = await ref
        .read(bookingItemRepositoryProvider)
        .conflicts(shopId);
    final dispatchConflicts = await ref
        .read(dispatchRepositoryProvider)
        .conflicts(shopId);
    final returnConflicts = await ref
        .read(returnRepositoryProvider)
        .conflicts(shopId);
    final financeConflicts = await ref
        .read(financeRepositoryProvider)
        .conflicts(shopId);
    if (mounted) {
      setState(() {
        _counts = counts;
        _conflicts = conflicts;
        _itemConflicts = itemConflicts;
        _bookingConflicts = bookingConflicts;
        _bookingItemConflicts = bookingItemConflicts;
        _dispatchConflicts = dispatchConflicts;
        _returnConflicts = returnConflicts;
        _financeConflicts = financeConflicts;
      });
    }
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> _sync() async {
    setState(() => _working = true);
    try {
      await ref.read(licenseControllerProvider.notifier).refresh();
      await _reload();
      if (mounted) {
        final strings = AppLocalizations.of(context);
        _message(
          ref.read(licenseControllerProvider).online &&
                  ref.read(syncControllerProvider).error == null
              ? strings.syncFinished
              : strings.syncFailed,
        );
      }
    } catch (_) {
      if (mounted) _message(AppLocalizations.of(context).syncFailed);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _export() async {
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot == null) return;
    setState(() => _working = true);
    try {
      final bytes = await ref
          .read(backupServiceProvider)
          .export(snapshot.shopId);
      final date = DateTime.now().toIso8601String().substring(0, 10);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: ['tentbook-backup-$date.json'],
        ),
      );
    } catch (_) {
      if (mounted) _message(AppLocalizations.of(context).backupFailed);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restore() async {
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot == null) return;
    final strings = AppLocalizations.of(context);
    Uint8List bytes;
    BackupPreview preview;
    try {
      const jsonFiles = XTypeGroup(
        label: 'TentBook JSON',
        extensions: ['json'],
        mimeTypes: ['application/json'],
      );
      final file = await openFile(acceptedTypeGroups: [jsonFiles]);
      if (file == null) return;
      bytes = await file.readAsBytes();
      preview = ref.read(backupServiceProvider).preview(bytes, snapshot.shopId);
    } catch (_) {
      _message(strings.restoreFailed);
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.restoreBackup),
        content: Text(
          '${strings.backupCreated}: ${AppFormat.date(context, preview.createdAt.toLocal())}\n'
          '${strings.backupRecords}: ${preview.recordCount}\n\n${strings.restoreWarning}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.restoreBackup),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await ref.read(backupServiceProvider).restore(bytes, snapshot.shopId);
      await ref.read(licenseControllerProvider.notifier).refresh();
      await _reload();
      _message(strings.restoreFinished);
    } catch (_) {
      _message(strings.restoreFailed);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _resolve(int sequence, {required bool keepLocal}) async {
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot == null) return;
    setState(() => _working = true);
    try {
      final repository = ref.read(syncRepositoryProvider);
      if (keepLocal) {
        await repository.keepLocal(snapshot.shopId, sequence);
      } else {
        await repository.useServer(snapshot.shopId, sequence);
      }
      await ref
          .read(syncControllerProvider.notifier)
          .run(
            shopId: snapshot.shopId,
            key: snapshot.licenseKey,
            deviceId: snapshot.deviceId,
          );
      await _reload();
    } catch (_) {
      if (mounted) _message(AppLocalizations.of(context).syncFailed);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final sync = ref.watch(syncControllerProvider);
    final writable = license.canWriteAt(DateTime.now().toUtc());
    final disabled = _working || sync.busy;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.syncAndBackup),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.go('/'),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                strings.syncAndBackup,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(strings.syncExplanation),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${strings.pendingChanges}: ${_counts?.pending ?? 0}',
                      ),
                      const SizedBox(height: 8),
                      Text('${strings.conflicts}: ${_counts?.conflicts ?? 0}'),
                      const SizedBox(height: 8),
                      Text(
                        '${strings.lastSync}: ${_counts?.lastSuccess == null ? strings.neverSynced : AppFormat.date(context, _counts!.lastSuccess!.toLocal())}',
                      ),
                      if (sync.error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          strings.syncFailed,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: disabled || !writable ? null : _sync,
                        icon: const Icon(Icons.sync),
                        label: Text(strings.syncNow),
                      ),
                    ],
                  ),
                ),
              ),
              if (_conflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  strings.conflicts,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(strings.conflictExplanation),
                for (final pending in _conflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pending.customer.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: false,
                                      ),
                                child: Text(strings.useServerCopy),
                              ),
                              FilledButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: true,
                                      ),
                                child: Text(strings.keepMyChanges),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_itemConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(strings.catalogConflict),
                for (final pending in _itemConflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pending.item.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: false,
                                      ),
                                child: Text(strings.useServerCopy),
                              ),
                              FilledButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: true,
                                      ),
                                child: Text(strings.keepMyChanges),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_bookingConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(strings.bookingConflict),
                for (final pending in _bookingConflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${pending.booking.eventStartDate} · ${pending.booking.venue ?? strings.bookings}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: false,
                                      ),
                                child: Text(strings.useServerCopy),
                              ),
                              FilledButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: true,
                                      ),
                                child: Text(strings.keepMyChanges),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_bookingItemConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(strings.bookingItemConflict),
                for (final pending in _bookingItemConflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pending.line.oneOffName ?? strings.bookingItems,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '${strings.bookingQuantity}: ${pending.line.quantity}',
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: false,
                                      ),
                                child: Text(strings.useServerCopy),
                              ),
                              FilledButton(
                                onPressed: disabled || !writable
                                    ? null
                                    : () => _resolve(
                                        pending.row.sequence,
                                        keepLocal: true,
                                      ),
                                child: Text(strings.keepMyChanges),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_dispatchConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(strings.dispatchConflict),
                for (final pending in _dispatchConflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${strings.dispatchStaff}: ${pending.record.staffName}',
                          ),
                          Text(
                            '${strings.dispatchRecipient}: '
                            '${pending.record.customerRepresentative ?? ''}',
                          ),
                          Text(
                            '${strings.bookingItems}: ${pending.lines.length}',
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: disabled || !writable
                                ? null
                                : () => _resolve(
                                    pending.row.sequence,
                                    keepLocal: false,
                                  ),
                            child: Text(strings.useServerCopy),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_returnConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(strings.returnConflict),
                for (final pending in _returnConflicts)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${pending.record.staffName} · '
                            '${pending.record.returnedAt.toLocal()}',
                          ),
                          Text(
                            '${strings.bookingItems}: ${pending.lines.length}',
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: disabled || !writable
                                ? null
                                : () => _resolve(
                                    pending.row.sequence,
                                    keepLocal: false,
                                  ),
                            child: Text(strings.useServerCopy),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_financeConflicts.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  strings.financeDetails,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(strings.conflictExplanation),
                for (final pending in _financeConflicts)
                  Card(
                    child: ListTile(
                      title: Text(
                        pending.entityType == 'invoice'
                            ? strings.financeInvoice
                            : pending.entityType == 'payment'
                            ? strings.financeAddPayment
                            : strings.financeDetails,
                      ),
                      subtitle: Text(pending.entityId),
                      trailing: OutlinedButton(
                        onPressed: disabled || !writable
                            ? null
                            : () =>
                                  _resolve(pending.sequence, keepLocal: false),
                        child: Text(strings.useServerCopy),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.backup,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(strings.backupExplanation),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: disabled ? null : _export,
                            icon: const Icon(Icons.ios_share),
                            label: Text(strings.exportBackup),
                          ),
                          OutlinedButton.icon(
                            onPressed: disabled || !writable ? null : _restore,
                            icon: const Icon(Icons.restore),
                            label: Text(strings.restoreBackup),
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
      ),
    );
  }
}
