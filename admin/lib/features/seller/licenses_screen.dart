import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import 'shop_picker.dart';

class LicensesScreen extends StatefulWidget {
  const LicensesScreen({
    super.key,
    required this.repository,
    required this.user,
  });
  final AdminRepository repository;
  final AdminUser user;

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  Shop? _shop;
  List<SellerLicense> _licenses = [];
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  Future<void> _chooseShop() async {
    final shop = await showDialog<Shop>(
      context: context,
      builder: (_) => ShopPicker(repository: widget.repository),
    );
    if (shop == null || !mounted) return;
    setState(() {
      _shop = shop;
      _licenses = [];
    });
    await _load();
  }

  Future<void> _load() async {
    if (_shop == null) return;
    final requestId = ++_requestId;
    final shopId = _shop!.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final licenses = await widget.repository.listLicenses(shopId);
      if (mounted && requestId == _requestId) {
        setState(() {
          _licenses = licenses;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _issue() async {
    final fields = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const LicenseEditor(),
    );
    if (fields == null || _shop == null) return;
    try {
      final issued = await widget.repository.issueLicense(_shop!.id, fields);
      await _load();
      if (mounted) await _showKey(issued.key);
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _renew(SellerLicense license) async {
    final fields = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => LicenseEditor(license: license),
    );
    if (fields == null || _shop == null) return;
    try {
      await widget.repository.renewLicense(_shop!.id, license.id, fields);
      await _load();
      _message('License updated');
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<bool> _confirm(String title, String explanation) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(explanation),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _revoke(SellerLicense license) async {
    if (!await _confirm(
      'Revoke license?',
      'The customer will lose access at their next online check.',
    )) {
      return;
    }
    try {
      await widget.repository.revokeLicense(_shop!.id, license.id);
      await _load();
      _message('License revoked');
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _regenerate(SellerLicense license) async {
    if (!await _confirm(
      'Regenerate key?',
      'The old key will stop working and all devices will be unbound. Share the new key with the customer.',
    )) {
      return;
    }
    try {
      final key = await widget.repository.regenerateLicense(
        _shop!.id,
        license.id,
      );
      await _load();
      if (mounted) await _showKey(key);
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _unbind(SellerLicense license, SellerDevice device) async {
    if (!await _confirm(
      'Unbind device?',
      'This device will need to activate again before its next online check.',
    )) {
      return;
    }
    try {
      await widget.repository.unbindDevice(_shop!.id, license.id, device.id);
      await _load();
      _message('Device unbound');
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _showKey(String key) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('License key'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Copy this key now. It is shown only once.'),
          const SizedBox(height: 16),
          SelectableText(key, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final canManage = widget.user.role == 'super_admin';
    final canIssue = !_licenses.any((item) => item.isActive);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Licenses',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const Text('Issue, renew and manage customer activation.'),
                  ],
                ),
                if (canManage && _shop != null && canIssue)
                  FilledButton.icon(
                    onPressed: _issue,
                    icon: const Icon(Icons.add),
                    label: const Text('Issue license'),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _chooseShop,
              icon: const Icon(Icons.storefront),
              label: Text(_shop == null ? 'Choose customer' : _shop!.shopName),
            ),
            const SizedBox(height: 16),
            if (_shop == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Choose a customer to view their licenses and devices.',
                  ),
                ),
              )
            else if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                child: ListTile(
                  title: Text(_error!),
                  trailing: TextButton(
                    onPressed: _load,
                    child: const Text('Retry'),
                  ),
                ),
              )
            else if (_licenses.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('No licenses issued yet.'),
                      if (canManage) ...[
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _issue,
                          child: const Text('Issue license'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              for (final license in _licenses)
                _licenseCard(context, license, canManage),
          ],
        ),
      ),
    );
  }

  Widget _licenseCard(
    BuildContext context,
    SellerLicense license,
    bool canManage,
  ) {
    final expired =
        license.expiresAt != null &&
        license.expiresAt!.isBefore(DateTime.now());
    final pending = license.startsAt.isAfter(DateTime.now());
    final status = license.status == 'revoked'
        ? 'Revoked'
        : expired
        ? 'Expired'
        : pending
        ? 'Not started'
        : 'Active';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  license.licenseType == 'lifetime'
                      ? 'Lifetime'
                      : 'Subscription',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Chip(label: Text(status)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Starts ${shortDate(license.startsAt)} · ${license.expiresAt == null ? 'No expiry' : 'Valid through ${shortDate(license.expiresAt!.subtract(const Duration(days: 1)))}'} · ${license.graceDays} offline grace days',
            ),
            if (canManage && license.isActive) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _renew(license),
                    child: const Text('Renew / edit'),
                  ),
                  OutlinedButton(
                    onPressed: () => _regenerate(license),
                    child: const Text('Regenerate key'),
                  ),
                  TextButton(
                    onPressed: () => _revoke(license),
                    child: const Text('Revoke'),
                  ),
                ],
              ),
            ],
            const Divider(height: 28),
            Text(
              'Activation devices',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (license.devices.isEmpty) const Text('No device activated yet.'),
            for (final device in license.devices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  device.platform == 'web'
                      ? Icons.language
                      : Icons.phone_android,
                ),
                title: Text(
                  device.deviceLabel?.isNotEmpty == true
                      ? device.deviceLabel!
                      : device.platform,
                ),
                subtitle: Text(
                  '${device.isBound ? 'Bound' : 'Unbound'} · ${shortDate(device.boundAt)}${device.lastCheckAt == null ? '' : ' · last checked ${shortDate(device.lastCheckAt!)}'}',
                ),
                trailing: canManage && device.isBound && license.isActive
                    ? TextButton(
                        onPressed: () => _unbind(license, device),
                        child: const Text('Unbind'),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class LicenseEditor extends StatefulWidget {
  const LicenseEditor({super.key, this.license});
  final SellerLicense? license;

  @override
  State<LicenseEditor> createState() => _LicenseEditorState();
}

class _LicenseEditorState extends State<LicenseEditor> {
  final _form = GlobalKey<FormState>();
  late String _type = widget.license?.licenseType ?? 'subscription';
  late DateTime _start = widget.license?.startsAt.toLocal() ?? DateTime.now();
  late DateTime? _validThrough = widget.license?.expiresAt?.toLocal().subtract(
    const Duration(days: 1),
  );
  late final _grace = TextEditingController(
    text: '${widget.license?.graceDays ?? 7}',
  );

  @override
  void dispose() {
    _grace.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _start,
    );
    if (date != null) setState(() => _start = date);
  }

  Future<void> _pickExpiry() async {
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _validThrough ?? _start,
    );
    if (date != null) setState(() => _validThrough = date);
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_validThrough != null &&
        DateTime(
          _validThrough!.year,
          _validThrough!.month,
          _validThrough!.day + 1,
        ).isBefore(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expiry must follow the start date.')),
      );
      return;
    }
    final expiry = _validThrough == null
        ? null
        : DateTime(
            _validThrough!.year,
            _validThrough!.month,
            _validThrough!.day + 1,
          ).toUtc().toIso8601String();
    Navigator.pop(
      context,
      widget.license == null
          ? <String, dynamic>{
              'licenseType': _type,
              'startsAt': DateTime(
                _start.year,
                _start.month,
                _start.day,
              ).toUtc().toIso8601String(),
              'expiresAt': expiry,
              'graceDays': int.parse(_grace.text),
            }
          : <String, dynamic>{
              'expiresAt': expiry,
              'graceDays': int.parse(_grace.text),
            },
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.license == null ? 'Issue license' : 'Renew / edit license',
    ),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.license == null) ...[
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'License type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'subscription',
                      child: Text('Subscription'),
                    ),
                    DropdownMenuItem(
                      value: 'lifetime',
                      child: Text('Lifetime'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _type = value ?? 'subscription'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _pickStart,
                  child: Text('Start date: ${shortDate(_start)}'),
                ),
              ] else
                Text('Start date: ${shortDate(_start)}'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _pickExpiry,
                child: Text(
                  _validThrough == null
                      ? 'Set expiry date'
                      : 'Valid through: ${shortDate(_validThrough!)}',
                ),
              ),
              if (_validThrough != null)
                TextButton(
                  onPressed: () => setState(() => _validThrough = null),
                  child: const Text('No expiry'),
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _grace,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Offline grace days',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final days = int.tryParse(value ?? '');
                  return days == null || days < 0 || days > 365
                      ? 'Enter 0 to 365 days'
                      : null;
                },
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
