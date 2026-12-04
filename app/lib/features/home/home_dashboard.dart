import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../bookings/booking_repository.dart';
import '../bookings/bookings_screen.dart';
import '../onboarding/license_controller.dart';

class HomeDashboard extends ConsumerWidget {
  const HomeDashboard({
    super.key,
    required this.onBookings,
    required this.onNewBooking,
  });
  final VoidCallback onBookings;
  final VoidCallback onNewBooking;

  void _showPreviewNotice(BuildContext context) {
    final strings = AppLocalizations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(strings.previewNotice)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final shopId = license.snapshot?.shopId;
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
        if (shopId != null)
          StreamBuilder(
            stream: ref.read(bookingRepositoryProvider).watchBookings(shopId),
            builder: (context, snapshot) {
              final today = DateTime.now();
              final key =
                  '${today.year.toString().padLeft(4, '0')}-'
                  '${today.month.toString().padLeft(2, '0')}-'
                  '${today.day.toString().padLeft(2, '0')}';
              final upcoming = (snapshot.data ?? [])
                  .where(
                    (booking) =>
                        booking.status != 'cancelled' &&
                        booking.eventEndDate.compareTo(key) >= 0,
                  )
                  .take(3)
                  .toList();
              if (upcoming.isEmpty) {
                return EmptyStateCard(
                  title: strings.noUpcomingBookings,
                  message: strings.noUpcomingHint,
                  icon: Icons.event_available_rounded,
                );
              }
              return Card(
                child: Column(
                  children: [
                    for (final booking in upcoming)
                      ListTile(
                        leading: const Icon(Icons.event_available_rounded),
                        title: Text(
                          '${booking.eventStartDate} · ${booking.venue ?? strings.bookings}',
                        ),
                        subtitle: Text(
                          bookingStatusLabel(strings, booking.status),
                        ),
                        onTap: onBookings,
                      ),
                  ],
                ),
              );
            },
          ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final newBooking = FilledButton.icon(
              onPressed: license.canWriteAt(DateTime.now().toUtc())
                  ? onNewBooking
                  : null,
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
