import 'package:flutter/material.dart';

import '../../core/admin_theme.dart';
import '../../data/admin_api.dart';
import '../customers/customers_screen.dart';
import '../seller/licenses_screen.dart';
import '../seller/payments_screen.dart';

class AdminWorkspaceScreen extends StatefulWidget {
  const AdminWorkspaceScreen({
    super.key,
    required this.repository,
    required this.user,
    required this.onSignOut,
  });
  final AdminRepository repository;
  final AdminUser user;
  final Future<void> Function() onSignOut;

  @override
  State<AdminWorkspaceScreen> createState() => _AdminWorkspaceScreenState();
}

class _AdminWorkspaceScreenState extends State<AdminWorkspaceScreen> {
  int _selected = 1;
  static const _labels = ['Overview', 'Customers', 'Licenses', 'Payments'];
  static const _icons = [
    Icons.space_dashboard_rounded,
    Icons.storefront_rounded,
    Icons.verified_user_rounded,
    Icons.payments_rounded,
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 800;
      final expanded = constraints.maxWidth >= 1200;
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AdminTheme.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.roofing_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'TentBook Console',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          actions: [
            if (wide)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(
                    widget.user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: AdminTheme.muted),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout_rounded),
              onPressed: widget.onSignOut,
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Row(
          children: [
            if (wide)
              NavigationRail(
                selectedIndex: _selected,
                onDestinationSelected: (value) =>
                    setState(() => _selected = value),
                extended: expanded,
                labelType: expanded
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                destinations: [
                  for (var i = 0; i < _labels.length; i++)
                    NavigationRailDestination(
                      icon: Icon(_icons[i]),
                      label: Text(_labels[i]),
                    ),
                ],
              ),
            Expanded(
              child: switch (_selected) {
                1 => CustomersScreen(
                  repository: widget.repository,
                  user: widget.user,
                ),
                2 => LicensesScreen(
                  repository: widget.repository,
                  user: widget.user,
                ),
                3 => PaymentsScreen(
                  repository: widget.repository,
                  user: widget.user,
                ),
                _ => _section(context),
              },
            ),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _selected,
                onDestinationSelected: (value) =>
                    setState(() => _selected = value),
                destinations: [
                  for (var i = 0; i < _labels.length; i++)
                    NavigationDestination(
                      icon: Icon(_icons[i]),
                      label: _labels[i],
                    ),
                ],
              ),
      );
    },
  );

  Widget _section(BuildContext context) {
    final overview = _selected == 0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              overview ? 'Seller workspace' : _labels[_selected],
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              overview
                  ? 'Manage customers, licenses and seller payments from one place.'
                  : 'This area is planned for a later phase.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            if (overview)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const Icon(
                    Icons.storefront_rounded,
                    color: AdminTheme.orange,
                    size: 32,
                  ),
                  title: const Text('Customer accounts'),
                  subtitle: const Text(
                    'Search shops, update profiles and record seller notes.',
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                  ),
                  onTap: () => setState(() => _selected = 1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
