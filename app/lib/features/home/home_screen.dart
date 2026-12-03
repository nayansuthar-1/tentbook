import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/widgets/tent_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import 'home_dashboard.dart';
import 'more_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  static const _icons = [
    Icons.home_rounded,
    Icons.calendar_month_rounded,
    Icons.inventory_2_rounded,
    Icons.currency_rupee_rounded,
    Icons.more_horiz_rounded,
  ];

  void _select(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final labels = [
      strings.home,
      strings.bookings,
      strings.items,
      strings.money,
      strings.more,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= AppLayout.desktopBreakpoint;
        final extended = constraints.maxWidth >= AppLayout.wideBreakpoint;
        return Scaffold(
          appBar: AppBar(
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
          ),
          body: Row(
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
                      0 => HomeDashboard(onBookings: () => _select(1)),
                      1 => _FeatureEmpty(
                        title: strings.bookings,
                        message: strings.noBookings,
                        detail: strings.noBookingsHint,
                        icon: Icons.calendar_month_rounded,
                      ),
                      2 => _FeatureEmpty(
                        title: strings.items,
                        message: strings.noItems,
                        detail: strings.noItemsHint,
                        icon: Icons.inventory_2_rounded,
                      ),
                      3 => _FeatureEmpty(
                        title: strings.money,
                        message: strings.noMoney,
                        detail: strings.noMoneyHint,
                        icon: Icons.currency_rupee_rounded,
                      ),
                      _ => const MorePanel(),
                    },
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _select,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  destinations: [
                    for (var index = 0; index < labels.length; index++)
                      NavigationDestination(
                        icon: Icon(_icons[index]),
                        label: labels[index],
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _FeatureEmpty extends StatelessWidget {
  const _FeatureEmpty({
    required this.title,
    required this.message,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String message;
  final String detail;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 18),
      EmptyStateCard(title: message, message: detail, icon: icon),
    ],
  );
}
