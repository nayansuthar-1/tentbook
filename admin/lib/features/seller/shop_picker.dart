import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/admin_api.dart';

class ShopPicker extends StatefulWidget {
  const ShopPicker({super.key, required this.repository});
  final AdminRepository repository;

  @override
  State<ShopPicker> createState() => _ShopPickerState();
}

class _ShopPickerState extends State<ShopPicker> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<Shop> _shops = [];
  String? _error;
  bool _loading = true;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.repository.listShops(query: _query.text.trim());
      if (mounted && requestId == _requestId) {
        setState(() {
          _shops = page.shops;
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

  @override
  Widget build(BuildContext context) => Dialog(
    child: SizedBox(
      width: 560,
      height: 560,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Choose customer',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _query,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Search shop, owner or phone',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), _load);
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: TextButton(
                      onPressed: _load,
                      child: Text('Retry: $_error'),
                    ),
                  )
                : _shops.isEmpty
                ? const Center(child: Text('No customers found'))
                : ListView.builder(
                    itemCount: _shops.length,
                    itemBuilder: (context, index) {
                      final shop = _shops[index];
                      return ListTile(
                        title: Text(shop.shopName),
                        subtitle: Text('${shop.ownerName} · ${shop.phone}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, shop),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

String inr(int rupees) {
  final negative = rupees < 0;
  final raw = rupees.abs().toString();
  if (raw.length <= 3) return '${negative ? '-' : ''}₹$raw';
  final tail = raw.substring(raw.length - 3);
  var head = raw.substring(0, raw.length - 3);
  final groups = <String>[];
  while (head.length > 2) {
    groups.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  if (head.isNotEmpty) groups.insert(0, head);
  return '${negative ? '-' : ''}₹${groups.join(',')},$tail';
}

String shortDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}
