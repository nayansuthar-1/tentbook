import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import 'license_controller.dart';
import 'license_status_card.dart';

class ActivationScreen extends ConsumerStatefulWidget {
  const ActivationScreen({super.key});

  @override
  ConsumerState<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends ConsumerState<ActivationScreen> {
  final _form = GlobalKey<FormState>();
  final _licenseKey = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _licenseKey.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    if (!_form.currentState!.validate()) return;
    final success = await ref
        .read(licenseControllerProvider.notifier)
        .activate(_licenseKey.text.trim().toUpperCase(), _phone.text.trim());
    if (success && mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        automaticallyImplyLeading: false,
        leading: license.snapshot == null
            ? null
            : IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
        actions: [
          IconButton(
            tooltip: strings.language,
            icon: const Icon(Icons.translate_rounded),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (sheetContext) => Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.language,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    const LanguagePicker(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= AppLayout.desktopBreakpoint;
          return Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, desktop ? 48 : 20, 16, 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Container(
                  padding: EdgeInsets.all(desktop ? 36 : 0),
                  decoration: desktop
                      ? BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.line),
                          borderRadius: BorderRadius.circular(16),
                        )
                      : null,
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (license.snapshot != null) ...[
                          LicenseStatusCard(
                            state: license,
                            onCheck: () => ref
                                .read(licenseControllerProvider.notifier)
                                .refresh(),
                          ),
                          const SizedBox(height: 24),
                        ],
                        const Center(child: BrandBadge(size: 76)),
                        const SizedBox(height: 16),
                        Text(
                          license.snapshot == null
                              ? strings.activateTitle
                              : strings.useAnotherLicense,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.tagline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.muted),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          strings.licenseKey,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _licenseKey,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          maxLength: 39,
                          decoration: InputDecoration(
                            hintText: strings.licenseKeyHint,
                            counterText: '',
                          ),
                          validator: (value) =>
                              RegExp(
                                r'^TB-(?:[A-F0-9]{8}-){3}[A-F0-9]{8}$',
                              ).hasMatch((value ?? '').trim().toUpperCase())
                              ? null
                              : strings.invalidKey,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.phoneNumber,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          decoration: InputDecoration(
                            hintText: strings.phoneHint,
                          ),
                          validator: (value) {
                            final phone = (value ?? '').trim();
                            final digits = phone.replaceAll(RegExp(r'\D'), '');
                            return RegExp(
                                      r'^\+?[0-9 -]{7,20}$',
                                    ).hasMatch(phone) &&
                                    digits.length >= 7 &&
                                    digits.length <= 15
                                ? null
                                : strings.phoneValidation;
                          },
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: license.checking ? null : _activate,
                          child: Text(strings.activate),
                        ),
                        if (license.error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            licenseMessage(strings, license.error),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                          if (license.error == 'update_required' &&
                              license.updateMessage != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              license.updateMessage!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 16),
                        Text(
                          strings.internetNeeded,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
