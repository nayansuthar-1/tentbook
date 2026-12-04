import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import 'shop_picker.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({
    super.key,
    required this.repository,
    required this.user,
  });
  final AdminRepository repository;
  final AdminUser user;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  Shop? _shop;
  SellerLedger? _ledger;
  bool _loading = false;
  String? _error;
  int _page = 1;
  int _requestId = 0;

  Future<void> _chooseShop() async {
    final shop = await showDialog<Shop>(
      context: context,
      builder: (_) => ShopPicker(repository: widget.repository),
    );
    if (shop == null || !mounted) return;
    setState(() {
      _shop = shop;
      _ledger = null;
      _page = 1;
    });
    await _load();
  }

  Future<void> _load() async {
    if (_shop == null) return;
    final requestId = ++_requestId;
    final shopId = _shop!.id;
    final page = _page;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ledger = await widget.repository.listPayments(shopId, page: page);
      if (mounted && requestId == _requestId) {
        setState(() {
          _ledger = ledger;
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

  Future<void> _record() async {
    final fields = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const PaymentEditor(),
    );
    if (fields == null || _shop == null) return;
    try {
      await widget.repository.recordPayment(_shop!.id, fields);
      _page = 1;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Entry recorded')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1100),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payments',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Text('Manual charges, receipts, refunds and balance.'),
                ],
              ),
              if (_shop != null && widget.user.role == 'super_admin')
                FilledButton.icon(
                  onPressed: _record,
                  icon: const Icon(Icons.add),
                  label: const Text('Record entry'),
                ),
            ],
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _chooseShop,
            icon: const Icon(Icons.storefront),
            label: Text(_shop == null ? 'Choose customer' : _shop!.shopName),
          ),
          const SizedBox(height: 16),
          if (_shop == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Choose a customer to view their seller payment ledger.',
                ),
              ),
            )
          else if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Card(
              child: ListTile(
                title: Text(_error!),
                trailing: TextButton(
                  onPressed: _load,
                  child: const Text('Retry'),
                ),
              ),
            )
          else if (_ledger != null) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 700;
                final cards = [
                  _total('Charges', _ledger!.chargesRupees),
                  _total('Receipts', _ledger!.receiptsRupees),
                  _total('Refunds', _ledger!.refundsRupees),
                  _total('Balance', _ledger!.balanceRupees),
                ];
                return wide
                    ? Row(
                        children: [
                          for (final card in cards) Expanded(child: card),
                        ],
                      )
                    : Wrap(
                        children: [
                          for (final card in cards)
                            SizedBox(
                              width: constraints.maxWidth / 2,
                              child: card,
                            ),
                        ],
                      );
              },
            ),
            const SizedBox(height: 16),
            Text('Entries', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (_ledger!.payments.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No entries recorded yet.'),
                ),
              )
            else
              for (final payment in _ledger!.payments)
                Card(
                  child: ListTile(
                    title: Text(
                      '${_label(payment.entryType)} · ${inr(payment.amountRupees)}',
                    ),
                    subtitle: Text(
                      '${shortDate(payment.occurredAt)} · ${payment.mode ?? 'No mode'} · ${payment.recordedBy}${payment.reference?.isNotEmpty == true ? '\nReference: ${payment.reference}' : ''}${payment.note?.isNotEmpty == true ? '\n${payment.note}' : ''}',
                    ),
                    isThreeLine:
                        payment.reference?.isNotEmpty == true ||
                        payment.note?.isNotEmpty == true,
                  ),
                ),
            if (_ledger!.total > 25)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Page $_page of ${(_ledger!.total / 25).ceil()}'),
                  IconButton(
                    tooltip: 'Previous page',
                    onPressed: _page <= 1
                        ? null
                        : () {
                            _page--;
                            _load();
                          },
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: 'Next page',
                    onPressed: _page >= (_ledger!.total / 25).ceil()
                        ? null
                        : () {
                            _page++;
                            _load();
                          },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ],
      ),
    ),
  );

  Widget _total(String label, int amount) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          const SizedBox(height: 6),
          Text(inr(amount), style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    ),
  );

  String _label(String type) => switch (type) {
    'charge' => 'Charge',
    'receipt' => 'Receipt',
    _ => 'Refund',
  };
}

class PaymentEditor extends StatefulWidget {
  const PaymentEditor({super.key});
  @override
  State<PaymentEditor> createState() => _PaymentEditorState();
}

class _PaymentEditorState extends State<PaymentEditor> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();
  String _type = 'charge';
  String? _mode;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null) setState(() => _date = date);
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final occurred = DateTime(_date.year, _date.month, _date.day, 12).toUtc();
    Navigator.pop(context, <String, dynamic>{
      'entryType': _type,
      'amountRupees': int.parse(_amount.text),
      'mode': _mode,
      'reference': _reference.text.trim().isEmpty
          ? null
          : _reference.text.trim(),
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'occurredAt': occurred.toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record seller entry'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Entry type'),
                items: const [
                  DropdownMenuItem(value: 'charge', child: Text('Charge')),
                  DropdownMenuItem(value: 'receipt', child: Text('Receipt')),
                  DropdownMenuItem(value: 'refund', child: Text('Refund')),
                ],
                onChanged: (value) => setState(() {
                  _type = value ?? 'charge';
                  if (_type == 'charge') _mode = null;
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount in rupees',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = int.tryParse(value ?? '');
                  return amount == null || amount < 1 || amount > 1000000000
                      ? 'Enter ₹1 to ₹1,00,00,00,000'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(_type),
                initialValue: _mode,
                decoration: const InputDecoration(labelText: 'Payment mode'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'upi', child: Text('UPI')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank')),
                ],
                onChanged: (value) => setState(() => _mode = value),
                validator: (_) => _type != 'charge' && _mode == null
                    ? 'Choose payment mode'
                    : null,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _pickDate,
                child: Text('Entry date: ${shortDate(_date)}'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reference,
                maxLength: 160,
                decoration: const InputDecoration(
                  labelText: 'Reference (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Record')),
    ],
  );
}
