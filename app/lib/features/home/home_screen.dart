import 'package:flutter/material.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;

  static const labels = [
    AppStrings.home,
    AppStrings.bookings,
    AppStrings.items,
    AppStrings.dues,
  ];
  static const icons = [
    Icons.home_rounded,
    Icons.calendar_month_rounded,
    Icons.inventory_2_rounded,
    Icons.currency_rupee_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 840;
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          title: Row(
            children: [
              const _BrandMark(),
              const SizedBox(width: 12),
              Text(AppStrings.appName,
                  style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
        body: Row(
          children: [
            if (wide)
              NavigationRail(
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) =>
                    setState(() => selectedIndex = index),
                extended: constraints.maxWidth >= 1100,
                labelType: constraints.maxWidth >= 1100
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationRailDestination(
                      icon: Icon(icons[i]),
                      label: Text(labels[i]),
                    ),
                ],
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 36 : 20,
                      vertical: 24,
                    ),
                    children: selectedIndex == 0
                        ? _homeContent(context, wide)
                        : _emptyContent(context),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) =>
                    setState(() => selectedIndex = index),
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
                ],
              ),
      );
    });
  }

  List<Widget> _homeContent(BuildContext context, bool wide) => [
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppTheme.ink,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.setupBadge,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.warmYellow,
                        letterSpacing: 1.4,
                      )),
              const SizedBox(height: 16),
              Text(AppStrings.welcome,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                      )),
              const SizedBox(height: 10),
              Text(AppStrings.welcomeDescription,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: const Color(0xFFE4F0EC),
                      )),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Text(AppStrings.today, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                const _IconTile(icon: Icons.event_available_rounded),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.todayEmpty,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(AppStrings.todayHint,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(AppStrings.quickAccess,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (wide)
          Row(children: [
            Expanded(child: _featureCard(1, AppStrings.bookingDetail)),
            const SizedBox(width: 12),
            Expanded(child: _featureCard(2, AppStrings.itemsDetail)),
            const SizedBox(width: 12),
            Expanded(child: _featureCard(3, AppStrings.duesDetail)),
          ])
        else ...[
          _featureCard(1, AppStrings.bookingDetail),
          const SizedBox(height: 12),
          _featureCard(2, AppStrings.itemsDetail),
          const SizedBox(height: 12),
          _featureCard(3, AppStrings.duesDetail),
        ],
      ];

  Widget _featureCard(int index, String detail) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => setState(() => selectedIndex = index),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IconTile(icon: icons[index]),
                const SizedBox(height: 18),
                Text(labels[index],
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(detail, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ),
      );

  List<Widget> _emptyContent(BuildContext context) => [
        Text(
          [
            AppStrings.home,
            AppStrings.bookingsTitle,
            AppStrings.itemsTitle,
            AppStrings.duesTitle,
          ][selectedIndex],
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(AppStrings.phaseTwo,
            style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(children: [
              _IconTile(icon: icons[selectedIndex]),
              const SizedBox(height: 16),
              Text(AppStrings.noRecords,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(AppStrings.noRecordsHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
            ]),
          ),
        ),
      ];
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppTheme.teal,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.roofing_rounded, color: Colors.white),
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppTheme.softTeal,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, color: AppTheme.teal, size: 28),
      );
}
