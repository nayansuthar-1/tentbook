import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../bookings/booking_repository.dart';
import '../bookings/bookings_screen.dart';
import '../onboarding/license_controller.dart';
import '../profile/profile_repository.dart';
import '../reports/report_repository.dart';
import 'admin_feed.dart';

class HomeDashboard extends ConsumerWidget {
  const HomeDashboard({
    super.key,
    required this.onBookings,
    required this.onNewBooking,
  });

  final VoidCallback onBookings;
  final VoidCallback onNewBooking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final shopId = license.snapshot?.shopId;
    final db = ref.read(appDatabaseProvider);
    final now = DateTime.now();
    final feed = ref.watch(adminFeedProvider);
    final announcements = feed.shopId == shopId
        ? feed.announcements.where((item) => item.activeAt(now.toUtc())).take(2)
        : <AppAnnouncement>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 32),
      children: [
        if (shopId != null)
          StreamBuilder<LocalShop?>(
            stream: (db.select(
              db.localShops,
            )..where((row) => row.id.equals(shopId))).watchSingleOrNull(),
            builder: (context, result) => Text(
              result.data?.shopName ?? strings.yourTentHouse,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          )
        else
          Text(
            strings.yourTentHouse,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        const SizedBox(height: 1),
        Text(
          DateFormat(
            'EEEE, d MMM yyyy',
            Localizations.localeOf(context).languageCode,
          ).format(now),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
        if (announcements.isNotEmpty) ...[
          const SizedBox(height: 20),
          for (final announcement in announcements)
            Card(
              child: InkWell(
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
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.campaign_outlined,
                        color: AppColors.orange,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.announcements,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: AppColors.orange),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              announcement.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              announcement.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: 24),
        if (shopId != null)
          StreamBuilder<ReportSnapshot>(
            stream: ref
                .read(reportRepositoryProvider)
                .watch(shopId, ReportRange.all),
            builder: (context, result) {
              final report = result.data;
              return LayoutBuilder(
                builder: (context, size) {
                  final dispatch = SummaryMetricCard(
                    title: strings.dispatchToday,
                    value: report == null ? '…' : '${report.todayDispatches}',
                    icon: Icons.local_shipping_outlined,
                    valueColor: AppColors.orange,
                    subtitle: strings.bookings,
                  );
                  final returns = SummaryMetricCard(
                    title: strings.returnsToday,
                    value: report == null ? '…' : '${report.todayReturns}',
                    icon: Icons.assignment_return_outlined,
                    subtitle: strings.bookings,
                  );
                  final dues = Card(
                    color: AppColors.orangeTint,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Color(0xFFF7D3BC)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.totalDues,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.muted),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  report == null
                                      ? '…'
                                      : AppFormat.rupees(report.allDuesRupees),
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(color: AppColors.red),
                                ),
                              ),
                              if (report != null && report.overdueBookings > 0)
                                TentStatusPill(
                                  label:
                                      '${report.overdueBookings} '
                                      '${strings.financeOverdue.toLowerCase()}',
                                  tone: TentStatusTone.red,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            report == null
                                ? strings.customersPending
                                : '${report.pendingCustomers} '
                                      '${strings.customersPending.toLowerCase()}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (size.maxWidth >= 760) {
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
                          const SizedBox(width: 12),
                          Expanded(child: returns),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(width: double.infinity, child: dues),
                    ],
                  );
                },
              );
            },
          ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 8),
        if (shopId != null)
          StreamBuilder<List<LocalBooking>>(
            stream: ref.read(bookingRepositoryProvider).watchBookings(shopId),
            builder: (context, bookingResult) => StreamBuilder<List<LocalCustomer>>(
              stream: ref
                  .read(bookingRepositoryProvider)
                  .watchCustomers(shopId),
              builder: (context, customerResult) {
                final names = {
                  for (final customer
                      in customerResult.data ?? <LocalCustomer>[])
                    customer.id: customer.name,
                };
                final today = DateFormat('yyyy-MM-dd').format(now);
                final upcoming = (bookingResult.data ?? <LocalBooking>[])
                    .where(
                      (booking) =>
                          booking.status != 'cancelled' &&
                          booking.eventEndDate.compareTo(today) >= 0,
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
                return Column(
                  children: [
                    for (final booking in upcoming) ...[
                      Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: onBookings,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    TentDateBadge(
                                      date: DateTime.parse(
                                        booking.eventStartDate,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            names[booking.customerId] ??
                                                strings.bookingCustomer,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${bookingEventLabel(strings, booking.eventType)} '
                                            '· ${booking.venue ?? strings.bookings}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: AppColors.muted,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TentStatusPill(
                                  label: bookingStatusLabel(
                                    strings,
                                    booking.status,
                                  ),
                                  tone:
                                      booking.status == 'confirmed' ||
                                          booking.status == 'returned'
                                      ? TentStatusTone.green
                                      : TentStatusTone.orange,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),
          ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, size) {
            final newBooking = FilledButton.icon(
              onPressed: license.canWriteAt(DateTime.now().toUtc())
                  ? onNewBooking
                  : null,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(strings.newBooking),
            );
            final dispatch = OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.orangeSoft,
                foregroundColor: AppColors.orange,
                side: BorderSide.none,
              ),
              onPressed: onBookings,
              child: Text(strings.dispatch),
            );
            if (size.maxWidth < 350) {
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
      ],
    );
  }
}
