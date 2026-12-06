import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import 'staff_session.dart';
import 'staff_work_repository.dart';

class StaffLoginScreen extends ConsumerStatefulWidget {
  const StaffLoginScreen({super.key});
  @override
  ConsumerState<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends ConsumerState<StaffLoginScreen> {
  String? _selectedId;
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pin.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final license = ref.read(licenseControllerProvider).snapshot;
    final members = ref.read(staffSessionProvider).members;
    final member = members.where((m) => m.id == _selectedId).firstOrNull;
    if (license == null || member == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final success = await ref
        .read(staffSessionProvider.notifier)
        .login(license, member, _pin.text);
    if (!mounted) return;
    if (success) {
      _pin.clear();
      if (member.role == 'staff') {
        final work = ref.read(staffWorkProvider);
        await work.flush(license, member.id);
        try {
          await work.refresh(license, member.id);
        } catch (_) {}
      } else if (StaffAuth.token != null) {
        await ref.read(licenseControllerProvider.notifier).refresh();
      }
    } else {
      setState(() => _error = AppLocalizations.of(context).staffWrongPin);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final members = ref
        .watch(staffSessionProvider)
        .members
        .where((member) => member.isActive)
        .toList();
    final selected = members.any((m) => m.id == _selectedId)
        ? _selectedId
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(strings.staffLogin)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(Icons.people_outline_rounded, size: 56),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                initialValue: selected,
                decoration: InputDecoration(labelText: strings.staffSelect),
                items: [
                  for (final member in members)
                    DropdownMenuItem(
                      value: member.id,
                      child: Text('${member.name} · ${member.role}'),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _selectedId = value),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: InputDecoration(labelText: strings.staffPin),
                onSubmitted: (_) => _login(),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy || selected == null || _pin.text.length < 6
                    ? null
                    : _login,
                child: Text(strings.staffSignIn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
