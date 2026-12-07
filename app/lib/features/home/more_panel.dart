import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../staff/staff_session.dart';
import '../onboarding/license_controller.dart';
import 'admin_feed.dart';

class MorePanel extends ConsumerWidget {
  const MorePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final staff = ref.watch(staffSessionProvider);
    final owner = !staff.configured || staff.current?.role == 'owner';
    final shopId = ref.watch(licenseControllerProvider).snapshot?.shopId;
    final feed = ref.watch(adminFeedProvider);
    final announcements = feed.shopId == shopId
        ? feed.announcements
              .where((item) => item.activeAt(DateTime.now().toUtc()))
              .toList()
        : <AppAnnouncement>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        Text(strings.more, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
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
        const SizedBox(height: 8),
        if (owner) ...[
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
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
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
              ),
              leading: const Icon(Icons.sync_rounded, color: AppColors.orange),
              title: Text(strings.syncAndBackup),
              subtitle: Text(strings.syncExplanation),
              onTap: () => context.go('/sync'),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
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
          const SizedBox(height: 8),
        ],
        if (staff.current != null) ...[
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
              ),
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(staff.current!.name),
              subtitle: Text(staff.current!.role),
              trailing: IconButton(
                tooltip: strings.staffSignOut,
                onPressed: () {
                  ref.read(staffSessionProvider.notifier).logout();
                  context.go('/');
                },
                icon: const Icon(Icons.logout),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final reports = _MoreTile(
              title: strings.reports,
              icon: Icons.bar_chart_rounded,
              onTap: () => context.go('/reports'),
            );
            final staff = _MoreTile(
              title: strings.staff,
              icon: Icons.people_outline_rounded,
              onTap: () => context.go('/staff'),
            );
            if (constraints.maxWidth < 560) {
              return Column(
                children: [reports, const SizedBox(height: 8), staff],
              );
            }
            return Row(
              children: [
                Expanded(child: reports),
                const SizedBox(width: 8),
                Expanded(child: staff),
              ],
            );
          },
        ),
        if (announcements.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            strings.announcements,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final announcement in announcements)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.campaign_outlined,
                  color: AppColors.orange,
                ),
                title: Text(announcement.title),
                subtitle: Text(
                  announcement.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(announcement.title),
                    content: SingleChildScrollView(
                      child: Text(announcement.body),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          MaterialLocalizations.of(context).closeButtonTooltip,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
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
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon, size: 24, color: AppColors.orange),
            const SizedBox(width: 12),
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
