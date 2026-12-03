import 'package:flutter/material.dart';

import '../../core/admin_strings.dart';
import '../../core/admin_theme.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int selectedIndex = 0;

  static const labels = [
    AdminStrings.overview,
    AdminStrings.customers,
    AdminStrings.licenses,
    AdminStrings.payments,
  ];
  static const icons = [
    Icons.space_dashboard_rounded,
    Icons.storefront_rounded,
    Icons.verified_user_rounded,
    Icons.payments_rounded,
  ];
  static const details = [
    '',
    AdminStrings.customersDetail,
    AdminStrings.licensesDetail,
    AdminStrings.paymentsDetail,
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 800;
          return Scaffold(
            appBar: AppBar(
              toolbarHeight: 76,
              title: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AdminTheme.teal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.roofing_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(AdminStrings.title,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
              ]),
            ),
            body: Row(children: [
              if (wide)
                NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: _select,
                  extended: constraints.maxWidth >= 1100,
                  labelType: constraints.maxWidth >= 1100
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  destinations: [
                    for (var i = 0; i < labels.length; i++)
                      NavigationRailDestination(
                          icon: Icon(icons[i]), label: Text(labels[i])),
                  ],
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: ListView(
                      padding: EdgeInsets.symmetric(
                          horizontal: wide ? 36 : 20, vertical: 24),
                      children: selectedIndex == 0
                          ? _overview(context, wide)
                          : _placeholder(context),
                    ),
                  ),
                ),
              ),
            ]),
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: _select,
                    destinations: [
                      for (var i = 0; i < labels.length; i++)
                        NavigationDestination(
                            icon: Icon(icons[i]), label: labels[i]),
                    ],
                  ),
          );
        },
      );

  void _select(int index) => setState(() => selectedIndex = index);

  List<Widget> _overview(BuildContext context, bool wide) => [
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AdminTheme.ink,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AdminStrings.foundation,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AdminTheme.accent,
                        letterSpacing: 1.4,
                      )),
              const SizedBox(height: 16),
              Text(AdminStrings.welcome,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                      )),
              const SizedBox(height: 10),
              Text(AdminStrings.intro,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: const Color(0xFFE4F0EC),
                      )),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Text(AdminStrings.workspace,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (wide)
          Row(children: [
            for (var i = 1; i < labels.length; i++) ...[
              if (i > 1) const SizedBox(width: 12),
              Expanded(child: _sectionCard(i)),
            ],
          ])
        else
          for (var i = 1; i < labels.length; i++) ...[
            _sectionCard(i),
            const SizedBox(height: 12),
          ],
      ];

  Widget _sectionCard(int index) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _select(index),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionIcon(icons[index]),
                const SizedBox(height: 18),
                Text(labels[index],
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(details[index],
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ),
      );

  List<Widget> _placeholder(BuildContext context) => [
        Text(labels[selectedIndex],
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(details[selectedIndex],
            style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(children: [
              _sectionIcon(icons[selectedIndex]),
              const SizedBox(height: 16),
              Text(AdminStrings.empty,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(AdminStrings.emptyDetail,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
            ]),
          ),
        ),
      ];

  Widget _sectionIcon(IconData icon) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AdminTheme.pale,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, color: AdminTheme.teal, size: 28),
      );
}
