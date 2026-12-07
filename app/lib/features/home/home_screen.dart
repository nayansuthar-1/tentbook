import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../onboarding/license_status_card.dart';
import 'home_dashboard.dart';
import '../items/items_screen.dart';
import '../bookings/bookings_screen.dart';
import '../bookings/booking_repository.dart';
import '../sync/sync_controller.dart';
import '../finance/finance_screen.dart';
import '../finance/due_notifications.dart';
import 'more_panel.dart';
import 'admin_feed.dart';
import '../staff/staff_session.dart';
import '../staff/staff_login_screen.dart';
import '../staff/staff_work_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final snapshot = ref.read(licenseControllerProvider).snapshot;
      if (snapshot != null) {
        unawaited(ref.read(staffSessionProvider.notifier).load(snapshot));
        _loadAdminFeed(ref.read(licenseControllerProvider));
      }
    });
  }

  static const _icons = [
    Icons.home_rounded,
    Icons.calendar_month_rounded,
    Icons.inventory_2_rounded,
    Icons.currency_rupee_rounded,
    Icons.more_horiz_rounded,
  ];

  void _select(int index) => setState(() => _selectedIndex = index);

  void _loadAdminFeed(LicenseState license) {
    final snapshot = license.snapshot;
    if (snapshot == null) return;
    final feed = ref.read(adminFeedProvider.notifier);
    unawaited(() async {
      await feed.loadCached(snapshot.shopId);
      if (license.online) {
        await feed.refresh(
          shopId: snapshot.shopId,
          key: snapshot.licenseKey,
          deviceId: snapshot.deviceId,
        );
      }
    }());
  }

  Future<void> _newBooking() async {
    final license = ref.read(licenseControllerProvider);
    final snapshot = license.snapshot;
    if (snapshot == null || !license.canWriteAt(DateTime.now().toUtc())) return;
    final customers = await ref
        .read(bookingRepositoryProvider)
        .watchCustomers(snapshot.shopId)
        .first;
    if (!mounted) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookingFormScreen(
          shopId: snapshot.shopId,
          customers: customers,
          selectedDate: DateTime.now(),
        ),
      ),
    );
    if (changed == true &&
        mounted &&
        ref.read(licenseControllerProvider).online) {
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: snapshot.shopId,
              key: snapshot.licenseKey,
              deviceId: snapshot.deviceId,
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<LicenseState>(licenseControllerProvider, (previous, next) {
      if (next.snapshot != null &&
          (previous?.snapshot?.shopId != next.snapshot?.shopId ||
              (next.online && previous?.online != true))) {
        _loadAdminFeed(next);
      }
    });
    final staff = ref.watch(staffSessionProvider);
    ref.listen<StaffState>(staffSessionProvider, (previous, next) {
      if (next.verified &&
          (previous?.verified != true ||
              previous?.current?.id != next.current?.id) &&
          (!next.configured ||
              next.current?.role == 'owner' ||
              next.current?.role == 'manager')) {
        final shopId = ref.read(licenseControllerProvider).snapshot?.shopId;
        if (shopId != null && mounted) {
          unawaited(
            ref
                .read(dueNotificationsProvider)
                .refresh(shopId, AppLocalizations.of(context))
                .catchError((Object _) {}),
          );
        }
      }
    });
    final currentShop = ref.watch(licenseControllerProvider).snapshot?.shopId;
    if (staff.loading || staff.shopId != currentShop) {
      if (currentShop != null && staff.shopId != currentShop) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final snapshot = ref.read(licenseControllerProvider).snapshot;
            if (snapshot != null) {
              ref.read(staffSessionProvider.notifier).load(snapshot);
            }
          }
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!staff.verified) {
      final strings = AppLocalizations.of(context);
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.staffNeedsOnline, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      final snapshot = ref
                          .read(licenseControllerProvider)
                          .snapshot;
                      if (snapshot != null) {
                        ref
                            .read(staffSessionProvider.notifier)
                            .refresh(snapshot);
                      }
                    },
                    child: Text(strings.staffRefresh),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (staff.configured && staff.current == null) {
      return const StaffLoginScreen();
    }
    if (staff.isStaff) return const StaffWorkScreen();
    final strings = AppLocalizations.of(context);
    final labels = [
      strings.home,
      strings.bookings,
      strings.items,
      strings.money,
      strings.more,
    ];
    final license = ref.watch(licenseControllerProvider);
    ref.listen<SyncStatus>(syncControllerProvider, (previous, next) {
      if (next.lastRunAt != null && next.lastRunAt != previous?.lastRunAt) {
        final shopId = ref.read(licenseControllerProvider).snapshot?.shopId;
        if (shopId != null && mounted) {
          unawaited(
            ref
                .read(dueNotificationsProvider)
                .refresh(shopId, AppLocalizations.of(context))
                .catchError((Object _) {}),
          );
        }
      }
    });
    final access = license.accessAt(DateTime.now().toUtc());
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= AppLayout.desktopBreakpoint;
        final extended = constraints.maxWidth >= AppLayout.wideBreakpoint;
        return Scaffold(
          appBar: desktop
              ? AppBar(
                  toolbarHeight: 70,
                  title: Row(
                    children: [
                      const BrandBadge(size: 40),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          strings.appName,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                )
              : null,
          body: SafeArea(
            top: !desktop,
            bottom: false,
            child: Column(
              children: [
                if (access != LicenseAccess.active)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: LicenseStatusCard(
                      state: license,
                      onCheck: () => ref
                          .read(licenseControllerProvider.notifier)
                          .refresh(),
                    ),
                  ),
                Expanded(
                  child: Row(
                    children: [
                      if (desktop)
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: _select,
                          extended: extended,
                          labelType: extended
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          destinations: [
                            for (var index = 0; index < labels.length; index++)
                              NavigationRailDestination(
                                icon: Icon(_icons[index]),
                                selectedIcon: Icon(
                                  _icons[index],
                                  color: AppColors.orange,
                                ),
                                label: Text(labels[index]),
                              ),
                          ],
                        ),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: AppLayout.maxContentWidth,
                            ),
                            child: switch (_selectedIndex) {
                              0 => HomeDashboard(
                                onBookings: () => _select(1),
                                onNewBooking: _newBooking,
                              ),
                              1 => const BookingsScreen(),
                              2 => const ItemsScreen(),
                              3 => const FinanceScreen(),
                              _ => const MorePanel(),
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: desktop
              ? null
              : TentBottomNavigation(
                  labels: labels,
                  icons: _icons,
                  selectedIndex: _selectedIndex,
                  onSelected: _select,
                ),
        );
      },
    );
  }
}
