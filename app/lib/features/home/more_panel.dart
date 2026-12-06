import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../staff/staff_session.dart';

class MorePanel extends ConsumerWidget {
  const MorePanel({super.key});

  void _showPreviewNotice(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).previewNotice)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final staff = ref.watch(staffSessionProvider);
    final owner = !staff.configured || staff.current?.role == 'owner';
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(strings.more, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.translate_rounded,
                      color: AppColors.orange,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      strings.language,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const LanguagePicker(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (owner)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              leading: const Icon(
                Icons.storefront_outlined,
                color: AppColors.orange,
              ),
              title: Text(strings.businessProfile),
              subtitle: Text(strings.businessProfileHint),
              onTap: () => context.go('/profile'),
            ),
          ),
        const SizedBox(height: 14),
        if (owner)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              leading: const Icon(Icons.sync_rounded, color: AppColors.orange),
              title: Text(strings.syncAndBackup),
              subtitle: Text(strings.syncExplanation),
              onTap: () => context.go('/sync'),
            ),
          ),
        const SizedBox(height: 14),
        if (owner)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              leading: const Icon(
                Icons.verified_user_outlined,
                color: AppColors.orange,
              ),
              title: Text(strings.licenseActivation),
              subtitle: Text(strings.licenseStatus),
              onTap: () => context.go('/activate'),
            ),
          ),
        const SizedBox(height: 14),
        if (staff.current != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(staff.current!.name),
              subtitle: Text(staff.current!.role),
              trailing: TextButton.icon(
                onPressed: () {
                  ref.read(staffSessionProvider.notifier).logout();
                  context.go('/');
                },
                icon: const Icon(Icons.logout),
                label: Text(strings.staffSignOut),
              ),
            ),
          ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final reports = _MoreTile(
              title: strings.reports,
              icon: Icons.bar_chart_rounded,
              onTap: () => _showPreviewNotice(context),
            );
            final staff = _MoreTile(
              title: strings.staff,
              icon: Icons.people_outline_rounded,
              onTap: () => context.go('/staff'),
            );
            if (constraints.maxWidth < 560) {
              return Column(
                children: [reports, const SizedBox(height: 14), staff],
              );
            }
            return Row(
              children: [
                Expanded(child: reports),
                const SizedBox(width: 14),
                Expanded(child: staff),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, size: 28, color: AppColors.orange),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
