import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../onboarding/license_status_card.dart';
import 'business_profile.dart';
import 'profile_repository.dart';
import '../sync/sync_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{
    for (final name in [
      'shopName',
      'ownerName',
      'phone',
      'address',
      'gstin',
      'upiId',
      'invoiceFooter',
      'invoiceTerms',
    ])
      name: TextEditingController(),
  };
  BusinessProfile? _profile;
  String? _logoPath;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(profileRepositoryProvider);
      final profile = await repository.load(snapshot.shopId);
      final pending = await repository.hasPending(snapshot.shopId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _logoPath = profile?.logoPath;
        _pending = pending;
        _loading = false;
      });
      if (profile != null) {
        for (final entry in _fields.entries) {
          entry.value.text = switch (entry.key) {
            'shopName' => profile.shopName,
            'ownerName' => profile.ownerName,
            'phone' => profile.phone,
            'address' => profile.address ?? '',
            'gstin' => profile.gstin ?? '',
            'upiId' => profile.upiId ?? '',
            'invoiceFooter' => profile.invoiceFooter ?? '',
            _ => profile.invoiceTerms ?? '',
          };
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'load';
          _loading = false;
        });
      }
    }
  }

  Future<void> _pickLogo(ImageSource source) async {
    final strings = AppLocalizations.of(context);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 512 * 1024) {
        if (mounted) _showMessage(strings.logoTooLarge);
        return;
      }
      final mime = bytes.length >= 4 && bytes[0] == 0xff && bytes[1] == 0xd8
          ? 'jpeg'
          : bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50
          ? 'png'
          : bytes.length >= 12 &&
                String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
                String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP'
          ? 'webp'
          : null;
      if (mime == null) {
        if (mounted) _showMessage(strings.profileSaveFailed);
        return;
      }
      if (mounted) {
        setState(
          () => _logoPath = 'data:image/$mime;base64,${base64Encode(bytes)}',
        );
      }
    } catch (_) {
      if (mounted) _showMessage(strings.profileSaveFailed);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final previous = _profile;
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (previous == null ||
        snapshot == null ||
        _saving ||
        !_form.currentState!.validate()) {
      return;
    }
    final strings = AppLocalizations.of(context);
    setState(() => _saving = true);
    final now = DateTime.now().toUtc();
    String? optional(String key) =>
        _fields[key]!.text.trim().isEmpty ? null : _fields[key]!.text.trim();
    final profile = BusinessProfile(
      id: snapshot.shopId,
      shopName: _fields['shopName']!.text.trim(),
      ownerName: _fields['ownerName']!.text.trim(),
      phone: _fields['phone']!.text.trim(),
      address: optional('address'),
      gstin: optional('gstin'),
      upiId: optional('upiId'),
      logoPath: _logoPath,
      invoiceFooter: optional('invoiceFooter'),
      invoiceTerms: optional('invoiceTerms'),
      createdAt: previous.createdAt,
      updatedAt: now,
    );
    try {
      final repository = ref.read(profileRepositoryProvider);
      await repository.saveDraft(profile);
      await ref.read(licenseControllerProvider.notifier).syncPendingProfile();
      final current = ref.read(licenseControllerProvider);
      if (current.online && current.snapshot != null) {
        final license = current.snapshot!;
        await ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: license.shopId,
              key: license.licenseKey,
              deviceId: license.deviceId,
            );
      }
      final saved = await repository.load(snapshot.shopId);
      final pending = await repository.hasPending(snapshot.shopId);
      if (mounted) {
        setState(() {
          _profile = saved;
          _pending = pending;
        });
        _showMessage(
          pending ? strings.profilePendingSync : strings.profileSaved,
        );
      }
    } catch (_) {
      if (mounted) _showMessage(strings.profileSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy() async {
    final profile = _profile;
    if (profile == null) return;
    await Clipboard.setData(
      ClipboardData(text: jsonEncode(profile.toExportJson())),
    );
    if (mounted) _showMessage(AppLocalizations.of(context).profileCopied);
  }

  Uint8List? get _logoBytes {
    final value = _logoPath;
    if (value == null || !value.startsWith('data:') || !value.contains(',')) {
      return null;
    }
    try {
      return base64Decode(value.split(',').last);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final readOnly = !license.canWriteAt(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.businessProfile),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: TextButton(
                    onPressed: _load,
                    child: Text(strings.profileLoadFailed),
                  ),
                )
              : _profile == null
              ? Center(child: Text(strings.noProfile))
              : Form(
                  key: _form,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 680;
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
                        children: [
                          if (readOnly) ...[
                            LicenseStatusCard(
                              state: license,
                              onCheck: () => ref
                                  .read(licenseControllerProvider.notifier)
                                  .refresh(),
                            ),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            strings.businessProfile,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 5),
                          Text(strings.businessProfileHint),
                          if (_pending) ...[
                            const SizedBox(height: 12),
                            Text(
                              strings.profilePendingSync,
                              style: const TextStyle(color: AppColors.orange),
                            ),
                          ],
                          const SizedBox(height: 20),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.shopLogo,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  if (_logoBytes != null)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        _logoBytes!,
                                        width: 110,
                                        height: 110,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.storefront_rounded,
                                      size: 70,
                                      color: AppColors.orange,
                                    ),
                                  if (!readOnly) ...[
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        OutlinedButton(
                                          onPressed: () =>
                                              _pickLogo(ImageSource.gallery),
                                          child: Text(strings.chooseLogo),
                                        ),
                                        if (!kIsWeb)
                                          OutlinedButton(
                                            onPressed: () =>
                                                _pickLogo(ImageSource.camera),
                                            child: Text(strings.takePhoto),
                                          ),
                                        if (_logoPath != null)
                                          TextButton(
                                            onPressed: () => setState(
                                              () => _logoPath = null,
                                            ),
                                            child: Text(strings.removeLogo),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _pair(
                            wide,
                            _field(
                              'shopName',
                              strings.shopName,
                              readOnly,
                              required: true,
                              max: 160,
                            ),
                            _field(
                              'ownerName',
                              strings.ownerName,
                              readOnly,
                              required: true,
                              max: 160,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _pair(
                            wide,
                            _field(
                              'phone',
                              strings.phoneNumber,
                              readOnly,
                              required: true,
                              max: 20,
                            ),
                            _field('gstin', strings.gstin, readOnly, max: 15),
                          ),
                          const SizedBox(height: 14),
                          _pair(
                            wide,
                            _field('upiId', strings.upiId, readOnly, max: 120),
                            _field(
                              'address',
                              strings.address,
                              readOnly,
                              max: 500,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'invoiceFooter',
                            strings.invoiceFooter,
                            readOnly,
                            max: 500,
                            lines: 2,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'invoiceTerms',
                            strings.invoiceTerms,
                            readOnly,
                            max: 1000,
                            lines: 3,
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              if (!readOnly)
                                FilledButton(
                                  onPressed: _saving ? null : _save,
                                  child: Text(strings.saveProfile),
                                ),
                              OutlinedButton.icon(
                                onPressed: _copy,
                                icon: const Icon(Icons.copy),
                                label: Text(strings.copyProfile),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }

  Widget _pair(bool wide, Widget first, Widget second) => wide
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 14),
            Expanded(child: second),
          ],
        )
      : Column(children: [first, const SizedBox(height: 14), second]);

  Widget _field(
    String key,
    String label,
    bool readOnly, {
    bool required = false,
    int max = 160,
    int lines = 1,
  }) => TextFormField(
    controller: _fields[key],
    readOnly: readOnly,
    maxLength: max,
    maxLines: lines,
    keyboardType: key == 'phone' ? TextInputType.phone : TextInputType.text,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) {
        return AppLocalizations.of(context).requiredField;
      }
      if (text.length > max) return AppLocalizations.of(context).requiredField;
      if (key == 'phone') {
        final digits = text.replaceAll(RegExp(r'\D'), '');
        if (digits.length < 7 ||
            digits.length > 15 ||
            !RegExp(r'^\+?[0-9 -]+$').hasMatch(text)) {
          return AppLocalizations.of(context).phoneValidation;
        }
      }
      return null;
    },
  );
}
