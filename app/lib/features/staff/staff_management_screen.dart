import 'dart:convert';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../profile/profile_repository.dart';
import 'staff_session.dart';

class StaffManagementScreen extends ConsumerStatefulWidget {
  const StaffManagementScreen({super.key});
  @override
  ConsumerState<StaffManagementScreen> createState() =>
      _StaffManagementScreenState();
}

class _StaffManagementScreenState extends ConsumerState<StaffManagementScreen> {
  bool _busy = false;
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _activity = [];

  Future<void> _cacheActivity(
    String shopId,
    List<Map<String, dynamic>> activity,
  ) async {
    final database = ref.read(appDatabaseProvider);
    await database.transaction(() async {
      for (final row in activity) {
        final occurred = DateTime.parse(row['occurredAt'] as String).toUtc();
        await database
            .into(database.localActivityLogs)
            .insertOnConflictUpdate(
              LocalActivityLogsCompanion.insert(
                id: row['id'] as String,
                shopId: shopId,
                staffId: Value(row['staffId'] as String?),
                action: row['action'] as String,
                targetType: row['targetType'] as String,
                targetId: row['targetId'] as String,
                detailsJson: jsonEncode(row['details']),
                occurredAt: occurred,
                createdAt: occurred,
                updatedAt: occurred,
              ),
            );
      }
    });
  }

  Future<List<Map<String, dynamic>>> _cachedActivity(String shopId) async {
    final database = ref.read(appDatabaseProvider);
    final rows =
        await (database.select(database.localActivityLogs)
              ..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
              ..limit(100))
            .get();
    final members = ref.read(staffSessionProvider).members;
    return [
      for (final row in rows)
        {
          'id': row.id,
          'action': row.action,
          'staffName': members
              .where((m) => m.id == row.staffId)
              .firstOrNull
              ?.name,
          'occurredAt': row.occurredAt.toIso8601String(),
        },
    ];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    final license = ref.read(licenseControllerProvider).snapshot;
    if (license == null) return;
    await ref.read(staffSessionProvider.notifier).refresh(license);
    final role = ref.read(staffSessionProvider).current?.role;
    if (role != 'owner' && role != 'manager') return;
    try {
      final gateway = ref.read(staffGatewayProvider);
      final assignments = await gateway.assignments(license);
      final activity = role == 'owner'
          ? await gateway.activity(license)
          : <Map<String, dynamic>>[];
      if (role == 'owner') await _cacheActivity(license.shopId, activity);
      if (mounted) {
        setState(() {
          _assignments = assignments;
          _activity = activity;
        });
      }
    } catch (_) {
      if (role == 'owner') {
        final activity = await _cachedActivity(license.shopId);
        if (mounted) setState(() => _activity = activity);
      }
    }
  }

  Future<void> _bootstrap() async {
    final strings = AppLocalizations.of(context);
    final license = ref.read(licenseControllerProvider).snapshot;
    if (license == null) return;
    final pin = TextEditingController();
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.staffPinSetup),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(strings.staffPinSetupHint),
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: InputDecoration(labelText: strings.staffPin),
              ),
            ],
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
      if (accepted != true || pin.text.length < 6) return;
      setState(() => _busy = true);
      final success = await ref
          .read(staffSessionProvider.notifier)
          .bootstrap(license, pin.text);
      if (success && mounted) context.go('/');
      if (!success && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.staffFailed)));
      }
    } finally {
      pin.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([StaffMember? member]) async {
    final strings = AppLocalizations.of(context);
    final license = ref.read(licenseControllerProvider).snapshot;
    if (license == null) return;
    final name = TextEditingController(text: member?.name ?? '');
    final phone = TextEditingController(text: member?.phone ?? '');
    final pin = TextEditingController();
    var role = member?.role ?? 'staff';
    var active = member?.isActive ?? true;
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialog) => AlertDialog(
            title: Text(
              member == null ? strings.staffAdd : strings.staffManage,
            ),
            content: SizedBox(
              width: 420,
              child: ListView(
                shrinkWrap: true,
                children: [
                  TextField(
                    controller: name,
                    maxLength: 160,
                    decoration: InputDecoration(labelText: strings.staffName),
                  ),
                  TextField(
                    controller: phone,
                    maxLength: 20,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: strings.staffPhone),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: InputDecoration(labelText: strings.staffRole),
                    items: [
                      DropdownMenuItem(
                        value: 'manager',
                        child: Text(strings.staffManager),
                      ),
                      DropdownMenuItem(
                        value: 'staff',
                        child: Text(strings.staffWorker),
                      ),
                    ],
                    onChanged: (value) => setDialog(() => role = value ?? role),
                  ),
                  TextField(
                    controller: pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                    ],
                    decoration: InputDecoration(labelText: strings.staffPin),
                  ),
                  if (member != null)
                    SwitchListTile(
                      title: Text(strings.staffActive),
                      value: active,
                      onChanged: (value) => setDialog(() => active = value),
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
                child: Text(strings.staffSave),
              ),
            ],
          ),
        ),
      );
      if (accepted != true ||
          name.text.trim().isEmpty ||
          (member == null && pin.text.length < 6) ||
          (pin.text.isNotEmpty && pin.text.length < 6)) {
        return;
      }
      setState(() => _busy = true);
      final gateway = ref.read(staffGatewayProvider);
      final data = <String, dynamic>{
        'name': name.text.trim(),
        'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
        'role': role,
        if (pin.text.isNotEmpty) 'pin': pin.text,
        if (member != null) 'isActive': active,
      };
      if (member == null) {
        await gateway.create(license, data);
      } else {
        await gateway.update(license, member.id, data);
      }
      await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.staffFailed)));
      }
    } finally {
      name.dispose();
      phone.dispose();
      pin.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin() async {
    final strings = AppLocalizations.of(context);
    final license = ref.read(licenseControllerProvider).snapshot;
    if (license == null) return;
    final currentPin = TextEditingController();
    final newPin = TextEditingController();
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.staffChangePin),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: InputDecoration(labelText: strings.staffCurrentPin),
              ),
              TextField(
                controller: newPin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: InputDecoration(labelText: strings.staffNewPin),
              ),
            ],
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
      if (accepted != true ||
          currentPin.text.length < 6 ||
          newPin.text.length < 6 ||
          currentPin.text == newPin.text) {
        return;
      }
      await ref
          .read(staffGatewayProvider)
          .changePin(license, currentPin.text, newPin.text);
      await ref.read(staffSessionProvider.notifier).pinChanged(license);
      if (mounted) context.go('/');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.staffFailed)));
      }
    } finally {
      currentPin.dispose();
      newPin.dispose();
    }
  }

  Future<void> _assign() async {
    final strings = AppLocalizations.of(context);
    final license = ref.read(licenseControllerProvider).snapshot;
    if (license == null) return;
    final bookings =
        await (ref
                .read(appDatabaseProvider)
                .select(ref.read(appDatabaseProvider).localBookings)
              ..where(
                (t) => t.shopId.equals(license.shopId) & t.deletedAt.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.eventStartDate)]))
            .get();
    if (!mounted) return;
    final workers = ref
        .read(staffSessionProvider)
        .members
        .where((m) => m.role == 'staff' && m.isActive)
        .toList();
    if (bookings.isEmpty || workers.isEmpty) return;
    String bookingId = bookings.first.id;
    String staffId = workers.first.id;
    var assigned = true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(strings.staffAssign),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: bookingId,
                  items: [
                    for (final booking in bookings)
                      DropdownMenuItem(
                        value: booking.id,
                        child: Text(
                          '${booking.eventStartDate} · ${booking.venue ?? booking.id}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setDialog(() => bookingId = v ?? bookingId),
                ),
                DropdownButtonFormField<String>(
                  initialValue: staffId,
                  items: [
                    for (final worker in workers)
                      DropdownMenuItem(
                        value: worker.id,
                        child: Text(worker.name),
                      ),
                  ],
                  onChanged: (v) => setDialog(() => staffId = v ?? staffId),
                ),
                SwitchListTile(
                  title: Text(strings.staffAssign),
                  value: assigned,
                  onChanged: (v) => setDialog(() => assigned = v),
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
              child: Text(strings.staffSave),
            ),
          ],
        ),
      ),
    );
    if (accepted != true) return;
    try {
      await ref
          .read(staffGatewayProvider)
          .assign(license, bookingId, staffId, assigned);
      await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.staffFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final state = ref.watch(staffSessionProvider);
    if (!state.configured) {
      return Scaffold(
        appBar: AppBar(
          title: Text(strings.staff),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/'),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.staffPinSetupHint),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _bootstrap,
                    child: Text(strings.staffPinSetup),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!state.canManage) {
      return Scaffold(
        appBar: AppBar(
          title: Text(strings.staff),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/'),
          ),
        ),
        body: Center(child: Text(strings.staffLogin)),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.staffManage),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.sync))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(strings.staffAdd),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _assign,
                icon: const Icon(Icons.assignment_ind_outlined),
                label: Text(strings.staffAssign),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _changePin,
                icon: const Icon(Icons.pin_outlined),
                label: Text(strings.staffChangePin),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final member in state.members)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                leading: CircleAvatar(
                  backgroundColor: AppColors.orangeSoft,
                  child: Text(
                    member.name.isEmpty
                        ? '?'
                        : member.name.substring(0, 1).toUpperCase(),
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: AppColors.orange),
                  ),
                ),
                title: Text(member.name),
                subtitle: Text(
                  member.role,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TentStatusPill(
                      label: member.isActive
                          ? strings.staffActive
                          : strings.staffInactive,
                      tone: member.isActive
                          ? TentStatusTone.green
                          : TentStatusTone.red,
                    ),
                    if (member.role != 'owner') ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.edit_outlined, size: 20),
                    ],
                  ],
                ),
                onTap: member.role == 'owner' ? null : () => _edit(member),
              ),
            ),
          if (_assignments.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              strings.staffAssign,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final entry in _assignments)
              ListTile(
                title: Text(entry['bookingId'] as String),
                subtitle: Text(
                  state.members
                          .where((m) => m.id == entry['staffId'])
                          .firstOrNull
                          ?.name ??
                      '',
                ),
              ),
          ],
          if (state.current?.role == 'owner') ...[
            const SizedBox(height: 16),
            Text(
              strings.staffActivity,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final entry in _activity)
              ListTile(
                title: Text(entry['action'] as String),
                subtitle: Text(
                  '${entry['staffName'] ?? ''} · ${entry['occurredAt']}',
                ),
              ),
          ],
        ],
      ),
    );
  }
}
