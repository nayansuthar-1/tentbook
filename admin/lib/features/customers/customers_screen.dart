import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/admin_theme.dart';
import '../../data/admin_api.dart';
import 'shop_editor.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.repository,
    required this.user,
  });
  final AdminRepository repository;
  final AdminUser user;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _search = TextEditingController();
  final _district = TextEditingController();
  Timer? _debounce;
  ShopPage? _result;
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _district.dispose();
    super.dispose();
  }

  void _scheduleSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _page = 1;
      _load();
    });
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.repository.listShops(
        query: _search.text.trim(),
        district: _district.text.trim(),
        page: _page,
      );
      if (mounted && requestId == _requestId) {
        setState(() {
          _result = result;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _openEditor(Shop? shop) async {
    final result = await showDialog<Shop>(
      context: context,
      builder: (_) => ShopEditor(repository: widget.repository, shop: shop),
    );
    if (result != null && mounted) {
      _page = 1;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(shop == null ? 'Customer added' : 'Customer updated'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 760;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 32 : 16,
              vertical: 24,
            ),
            children: [
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _heading(context)),
                    if (widget.user.canCreateShop)
                      FilledButton.icon(
                        onPressed: () => _openEditor(null),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add customer'),
                      ),
                  ],
                )
              else ...[
                _heading(context),
                if (widget.user.canCreateShop) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _openEditor(null),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add customer'),
                  ),
                ],
              ],
              const SizedBox(height: 24),
              if (wide)
                Row(
                  children: [
                    Expanded(flex: 2, child: _searchField()),
                    const SizedBox(width: 12),
                    Expanded(child: _districtField()),
                  ],
                )
              else ...[
                _searchField(),
                const SizedBox(height: 12),
                _districtField(),
              ],
              const SizedBox(height: 20),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Text(
                  '${_result!.total} customer${_result!.total == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (_result!.shops.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.storefront_outlined,
                            size: 48,
                            color: AdminTheme.orange,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No customers found',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          const Text('Try another search or district.'),
                        ],
                      ),
                    ),
                  )
                else if (wide)
                  _wideList(context)
                else
                  for (final shop in _result!.shops)
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          shop.shopName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${shop.ownerName} · ${shop.phone}\n${_location(shop)}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openEditor(shop),
                      ),
                    ),
                if (_result!.total > 25) _pagination(),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _heading(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Customers', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 5),
      Text(
        'Manage tent-house shops, owner details and seller notes.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ],
  );

  Widget _searchField() => TextField(
    controller: _search,
    onChanged: _scheduleSearch,
    decoration: const InputDecoration(
      labelText: 'Search customers',
      hintText: 'Shop, owner or phone',
      prefixIcon: Icon(Icons.search_rounded),
      border: OutlineInputBorder(),
    ),
  );

  Widget _districtField() => TextField(
    controller: _district,
    onChanged: _scheduleSearch,
    decoration: const InputDecoration(
      labelText: 'Filter by district',
      hintText: 'All districts',
      prefixIcon: Icon(Icons.filter_alt_outlined),
      border: OutlineInputBorder(),
    ),
  );

  Widget _wideList(BuildContext context) => Card(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: const [
              Expanded(
                flex: 3,
                child: Text(
                  'SHOP',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'OWNER',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'PHONE',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'LOCATION',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              SizedBox(width: 24),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final shop in _result!.shops) ...[
          InkWell(
            onTap: () => _openEditor(shop),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      shop.shopName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      shop.ownerName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(shop.phone, overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      _location(shop),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 20),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ],
    ),
  );

  String _location(Shop shop) {
    final parts = [
      shop.town,
      shop.district,
    ].where((value) => value != null && value.isNotEmpty).toList();
    return parts.isEmpty ? 'Location not set' : parts.join(', ');
  }

  Widget _pagination() {
    final count = (_result!.total / 25).ceil();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('Page $_page of $count'),
          IconButton(
            tooltip: 'Previous page',
            onPressed: _page <= 1
                ? null
                : () {
                    _page--;
                    _load();
                  },
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: _page >= count
                ? null
                : () {
                    _page++;
                    _load();
                  },
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}
