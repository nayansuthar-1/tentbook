import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../data/admin_api.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({
    super.key,
    required this.repository,
    required this.onCustomers,
    required this.onTools,
  });
  final AdminRepository repository;
  final VoidCallback onCustomers;
  final VoidCallback onTools;

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  late Future<SellerDashboard> _future = widget.repository.dashboard();

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1120),
      child: FutureBuilder<SellerDashboard>(
        future: _future,
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Overview',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh overview',
                  icon: const Icon(Icons.refresh),
                  onPressed: () =>
                      setState(() => _future = widget.repository.dashboard()),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              'Your seller workspace at a glance.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AdminTheme.muted),
            ),
            const SizedBox(height: 22),
            if (snapshot.hasError)
              _message(context, snapshot.error.toString())
            else if (!snapshot.hasData)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 840
                      ? 4
                      : width >= 500
                      ? 2
                      : 1;
                  final data = snapshot.data!;
                  final cards = [
                    _metric(
                      context,
                      'Customer shops',
                      '${data.shops}',
                      Icons.storefront_outlined,
                    ),
                    _metric(
                      context,
                      'Licenses issued',
                      '${data.totalLicenses}',
                      Icons.verified_user_outlined,
                    ),
                    _metric(
                      context,
                      'Active licenses',
                      '${data.activeLicenses}',
                      Icons.check_circle_outline,
                    ),
                    _metric(
                      context,
                      'Expired licenses',
                      '${data.expiredLicenses}',
                      Icons.schedule_outlined,
                    ),
                    _metric(
                      context,
                      'Activated devices',
                      '${data.activatedDevices}',
                      Icons.phonelink_outlined,
                    ),
                    _metric(
                      context,
                      'Active in 30 days',
                      '${data.recentlyActiveDevices}',
                      Icons.trending_up_outlined,
                    ),
                    _metric(
                      context,
                      'Open tickets',
                      '${data.openTickets}',
                      Icons.support_agent_outlined,
                    ),
                    _metric(
                      context,
                      'Seller balance',
                      '₹${NumberFormat.decimalPattern('en_IN').format(int.parse(data.balanceRupees))}',
                      Icons.account_balance_wallet_outlined,
                    ),
                  ];
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final card in cards)
                        SizedBox(
                          width: (width - (columns - 1) * 12) / columns,
                          child: card,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              if (snapshot.data!.districts.isNotEmpty) ...[
                Text(
                  'Customers by district',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      for (final district in snapshot.data!.districts)
                        ListTile(
                          dense: true,
                          title: Text(district['name'] as String),
                          trailing: Text('${district['shops']}'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
              ],
              Text(
                'Recent customers',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (snapshot.data!.recentShops.isEmpty)
                _message(context, 'No customer shops yet.')
              else
                Card(
                  child: Column(
                    children: [
                      for (final shop in snapshot.data!.recentShops)
                        ListTile(
                          title: Text(shop['shopName'] as String),
                          subtitle: Text(shop['ownerName'] as String),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: widget.onCustomers,
                        ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: widget.onCustomers,
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('Customers'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onTools,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Admin tools'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _metric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 21, color: AdminTheme.orange),
          const SizedBox(height: 18),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AdminTheme.muted),
          ),
        ],
      ),
    ),
  );

  Widget _message(BuildContext context, String message) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
    ),
  );
}
