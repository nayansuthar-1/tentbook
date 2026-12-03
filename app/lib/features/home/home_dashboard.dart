import 'package:flutter/material.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({super.key, required this.onBookings});
  final VoidCallback onBookings;

  void _showPreviewNotice(BuildContext context) {
    final strings = AppLocalizations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(strings.previewNotice)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        Text(
          strings.yourTentHouse,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          AppFormat.date(context, DateTime.now()),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (context, constraints) {
            final dispatch = SummaryMetricCard(
              title: strings.dispatchToday,
              value: '0',
              icon: Icons.local_shipping_outlined,
              valueColor: AppColors.orange,
            );
            final returns = SummaryMetricCard(
              title: strings.returnsToday,
              value: '0',
              icon: Icons.assignment_return_outlined,
            );
            final dues = SummaryMetricCard(
              title: strings.totalDues,
              value: AppFormat.rupees(0),
              icon: Icons.currency_rupee_rounded,
              subtitle: strings.customersPending,
              valueColor: AppColors.red,
              background: AppColors.orangeSoft,
            );
            if (constraints.maxWidth >= 760) {
              return Row(
                children: [
                  Expanded(child: dispatch),
                  const SizedBox(width: 12),
                  Expanded(child: returns),
                  const SizedBox(width: 12),
                  Expanded(child: dues),
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: dispatch),
                    const SizedBox(width: 10),
                    Expanded(child: returns),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: dues),
              ],
            );
          },
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                strings.upcomingBookings,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(onPressed: onBookings, child: Text(strings.seeAll)),
          ],
        ),
        const SizedBox(height: 12),
        EmptyStateCard(
          title: strings.noUpcomingBookings,
          message: strings.noUpcomingHint,
          icon: Icons.event_available_rounded,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final newBooking = FilledButton.icon(
              onPressed: () => _showPreviewNotice(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(strings.newBooking),
            );
            final dispatch = OutlinedButton.icon(
              onPressed: () => _showPreviewNotice(context),
              icon: const Icon(Icons.local_shipping_outlined),
              label: Text(strings.dispatch),
            );
            if (constraints.maxWidth < 390) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [newBooking, const SizedBox(height: 10), dispatch],
              );
            }
            return Row(
              children: [
                Expanded(child: newBooking),
                const SizedBox(width: 10),
                Expanded(child: dispatch),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Card(
          color: AppColors.blueSoft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    strings.previewNotice,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
