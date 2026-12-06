import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../core/database/app_database.dart';
import '../onboarding/license_controller.dart';
import 'staff_session.dart';
import 'staff_work_repository.dart';

class StaffWorkScreen extends ConsumerStatefulWidget {
  const StaffWorkScreen({super.key});
  @override
  ConsumerState<StaffWorkScreen> createState() => _StaffWorkScreenState();
}

class _StaffWorkScreenState extends ConsumerState<StaffWorkScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final license = ref.read(licenseControllerProvider).snapshot;
    final member = ref.read(staffSessionProvider).current;
    if (license == null || member == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(staffSessionProvider.notifier).refresh(license);
      if (ref.read(staffSessionProvider).current?.id != member.id) return;
      final work = ref.read(staffWorkProvider);
      await work.flush(license, member.id);
      if (StaffAuth.token != null) await work.refresh(license, member.id);
    } catch (_) {
      // Cached assignments remain usable offline.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record(Map<String, dynamic> task, String kind) async {
    final strings = AppLocalizations.of(context);
    final member = ref.read(staffSessionProvider).current;
    final license = ref.read(licenseControllerProvider).snapshot;
    if (member == null || license == null) return;
    final lines = (task['lines'] as List).cast<Map<String, dynamic>>();
    final sent = {
      for (final row in (task['dispatch']?['lines'] as List? ?? []))
        (row as Map<String, dynamic>)['bookingItemId'] as String:
            row['quantity'] as int,
    };
    final used = {
      for (final row in (task['returned'] as List? ?? []))
        (row as Map<String, dynamic>)['bookingItemId'] as String:
            (row['returned'] as int) + (row['lost'] as int),
    };
    final included = kind == 'dispatch'
        ? lines
        : lines
              .where(
                (line) => (sent[line['id']] ?? 0) > (used[line['id']] ?? 0),
              )
              .toList();
    final inputs = <String, List<TextEditingController>>{};
    for (final line in included) {
      final max = kind == 'dispatch'
          ? line['quantity'] as int
          : (sent[line['id']] ?? 0) - (used[line['id']] ?? 0);
      inputs[line['id'] as String] = [
        TextEditingController(text: '$max'),
        if (kind == 'return') TextEditingController(text: '0'),
        if (kind == 'return') TextEditingController(text: '0'),
      ];
    }
    final recipient = TextEditingController();
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            kind == 'dispatch' ? strings.staffDispatch : strings.staffReturn,
          ),
          content: SizedBox(
            width: 480,
            height: MediaQuery.sizeOf(context).height * 0.55,
            child: ListView(
              children: [
                if (kind == 'dispatch')
                  TextField(
                    controller: recipient,
                    maxLength: 160,
                    decoration: InputDecoration(
                      labelText: strings.staffRecipient,
                    ),
                  ),
                for (final line in included) ...[
                  const SizedBox(height: 12),
                  Text('${line['name']} · ${line['unit']}'),
                  Text(
                    kind == 'dispatch'
                        ? '${strings.bookingQuantity}: ${line['quantity']}'
                        : '${strings.bookingQuantity}: ${(sent[line['id']] ?? 0) - (used[line['id']] ?? 0)}',
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < inputs[line['id']]!.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: TextField(
                              controller: inputs[line['id']]![i],
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: InputDecoration(
                                labelText: kind == 'dispatch'
                                    ? strings.staffLoaded
                                    : i == 0
                                    ? strings.staffReturned
                                    : i == 1
                                    ? strings.staffDamaged
                                    : strings.staffLost,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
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
              child: Text(strings.staffSave),
            ),
          ],
        ),
      );
      if (saved != true || !mounted) return;
      final payloadLines = <Map<String, dynamic>>[];
      for (final line in included) {
        final row = inputs[line['id']]!;
        final values = row.map((c) => int.tryParse(c.text)).toList();
        final max = kind == 'dispatch'
            ? line['quantity'] as int
            : (sent[line['id']] ?? 0) - (used[line['id']] ?? 0);
        if (values.any((v) => v == null) ||
            values[0]! < 0 ||
            (kind == 'dispatch' && values[0]! > max) ||
            (kind == 'return' &&
                (values[1]! > values[0]! || values[0]! + values[2]! > max))) {
          throw const FormatException('Invalid count');
        }
        if (kind == 'dispatch' && values[0]! > 0) {
          payloadLines.add({
            'id': const Uuid().v4(),
            'bookingItemId': line['id'],
            'quantity': values[0],
          });
        } else if (kind == 'return' && values[0]! + values[2]! > 0) {
          payloadLines.add({
            'id': const Uuid().v4(),
            'bookingItemId': line['id'],
            'returnedQuantity': values[0],
            'damagedQuantity': values[1],
            'lostQuantity': values[2],
            'chargeOverrideRupees': null,
            'chargeWaived': false,
          });
        }
      }
      if (payloadLines.isEmpty ||
          kind == 'dispatch' && recipient.text.trim().isEmpty) {
        throw const FormatException('Missing details');
      }
      final data = <String, dynamic>{
        'bookingId': task['id'],
        'staffName': member.name,
        if (kind == 'dispatch') ...{
          'customerRepresentative': recipient.text.trim(),
          'proofImagePath': null,
          'dispatchedAt': DateTime.now().toUtc().toIso8601String(),
        } else ...{
          'returnedAt': DateTime.now().toUtc().toIso8601String(),
          'notes': null,
        },
        'lines': payloadLines,
      };
      await ref
          .read(staffWorkProvider)
          .addAction(license.shopId, member.id, kind, data);
      await ref.read(staffWorkProvider).flush(license, member.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.staffSavedOffline)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.staffFailed)));
      }
    } finally {
      recipient.dispose();
      for (final row in inputs.values) {
        for (final controller in row) {
          controller.dispose();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final member = ref.watch(staffSessionProvider).current;
    final snapshot = license.snapshot;
    if (member == null || snapshot == null) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.staffTasks),
        actions: [
          IconButton(
            tooltip: strings.staffRefresh,
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.sync),
          ),
          IconButton(
            tooltip: strings.staffSignOut,
            onPressed: () => ref.read(staffSessionProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          StreamBuilder<List<LocalStaffAction>>(
            stream: ref
                .read(staffWorkProvider)
                .watchPending(snapshot.shopId, member.id),
            builder: (context, result) {
              final pending = result.data ?? [];
              if (pending.isEmpty) return const SizedBox.shrink();
              return Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text('${strings.staffPending}: ${pending.length}'),
                    ),
                    for (final action in pending)
                      if (action.lastError != null)
                        ListTile(
                          title: Text(strings.staffConflict),
                          subtitle: Text(action.kind),
                          trailing: TextButton(
                            onPressed: StaffAuth.token == null
                                ? null
                                : () async {
                                    try {
                                      await ref
                                          .read(staffGatewayProvider)
                                          .assigned(snapshot);
                                      await ref
                                          .read(staffWorkProvider)
                                          .discard(
                                            snapshot.shopId,
                                            member.id,
                                            action.id,
                                          );
                                      await _refresh();
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(strings.staffFailed),
                                          ),
                                        );
                                      }
                                    }
                                  },
                            child: Text(strings.staffUseServer),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: StreamBuilder<List<LocalStaffTask>>(
              stream: ref
                  .read(staffWorkProvider)
                  .watch(snapshot.shopId, member.id),
              builder: (context, result) {
                final tasks = result.data ?? [];
                if (tasks.isEmpty) {
                  return Center(child: Text(strings.staffNoTasks));
                }
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final row in tasks)
                      Builder(
                        builder: (context) {
                          final task =
                              jsonDecode(row.snapshotJson)
                                  as Map<String, dynamic>;
                          final status = task['status'] as String;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task['customerName'] as String,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${task['venue'] ?? ''} · ${task['eventStartDate']}',
                                  ),
                                  Text(status),
                                  const SizedBox(height: 8),
                                  for (final line in task['lines'] as List)
                                    Text(
                                      '${line['name']} · ${line['quantity']} ${line['unit']}',
                                    ),
                                  if (license.canWriteAt(
                                    DateTime.now().toUtc(),
                                  ))
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: status == 'confirmed'
                                          ? FilledButton(
                                              onPressed: () =>
                                                  _record(task, 'dispatch'),
                                              child: Text(
                                                strings.staffDispatch,
                                              ),
                                            )
                                          : status == 'dispatched'
                                          ? FilledButton(
                                              onPressed: () =>
                                                  _record(task, 'return'),
                                              child: Text(strings.staffReturn),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
