import 'package:flutter/material.dart';

import '../../data/admin_api.dart';

class ShopEditor extends StatefulWidget {
  const ShopEditor({super.key, required this.repository, this.shop});
  final AdminRepository repository;
  final Shop? shop;

  @override
  State<ShopEditor> createState() => _ShopEditorState();
}

class _ShopEditorState extends State<ShopEditor> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields = {
    'shopName': TextEditingController(text: widget.shop?.shopName ?? ''),
    'ownerName': TextEditingController(text: widget.shop?.ownerName ?? ''),
    'phone': TextEditingController(text: widget.shop?.phone ?? ''),
    'town': TextEditingController(text: widget.shop?.town ?? ''),
    'district': TextEditingController(text: widget.shop?.district ?? ''),
    'address': TextEditingController(text: widget.shop?.address ?? ''),
    'gstin': TextEditingController(text: widget.shop?.gstin ?? ''),
    'upiId': TextEditingController(text: widget.shop?.upiId ?? ''),
    'salesReferrer': TextEditingController(
      text: widget.shop?.salesReferrer ?? '',
    ),
    'invoiceFooter': TextEditingController(
      text: widget.shop?.invoiceFooter ?? '',
    ),
    'invoiceTerms': TextEditingController(
      text: widget.shop?.invoiceTerms ?? '',
    ),
  };
  final _note = TextEditingController();
  List<ShopNote> _notes = [];
  bool _notesLoading = false;
  bool _saving = false;
  bool _addingNote = false;
  String _ticketStatus = 'open';
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.shop != null) _loadNotes();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    setState(() => _notesLoading = true);
    try {
      final notes = await widget.repository.listNotes(widget.shop!.id);
      if (mounted) {
        setState(() {
          _notes = notes;
          _notesLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _notesLoading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final values = _fields.map(
      (key, controller) => MapEntry(key, controller.text.trim()),
    );
    try {
      final shop = widget.shop == null
          ? await widget.repository.createShop(values)
          : await widget.repository.updateShop(widget.shop!.id, values);
      if (mounted) Navigator.of(context).pop(shop);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addNote() async {
    final value = _note.text.trim();
    if (value.isEmpty || _addingNote) return;
    setState(() {
      _addingNote = true;
      _error = null;
    });
    try {
      final note = await widget.repository.addNote(
        widget.shop!.id,
        value,
        _ticketStatus,
      );
      if (mounted) {
        setState(() {
          _notes.insert(0, note);
          _note.clear();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _addingNote = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    final wide = size.width >= 700;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: wide ? 24 : 8,
        vertical: 16,
      ),
      child: SizedBox(
        width: 760,
        height: size.height - keyboardHeight - 32,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.shop == null ? 'Add customer' : 'Customer profile',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  key: const Key('shop-editor-scroll'),
                  padding: const EdgeInsets.all(24),
                  children: [
                    _pair(
                      wide,
                      _field('Shop name', 'shopName', required: true, max: 160),
                      _field(
                        'Owner name',
                        'ownerName',
                        required: true,
                        max: 160,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _pair(
                      wide,
                      _field('Phone', 'phone', required: true, max: 20),
                      _field('Town', 'town', max: 120),
                    ),
                    const SizedBox(height: 14),
                    _pair(
                      wide,
                      _field('District', 'district', max: 120),
                      _field('Sales referrer', 'salesReferrer', max: 160),
                    ),
                    const SizedBox(height: 14),
                    _field('Address', 'address', max: 500, lines: 2),
                    const SizedBox(height: 14),
                    _pair(
                      wide,
                      _field('GSTIN', 'gstin', max: 15),
                      _field('UPI ID', 'upiId', max: 120),
                    ),
                    const SizedBox(height: 14),
                    _field(
                      'Invoice footer',
                      'invoiceFooter',
                      max: 500,
                      lines: 2,
                    ),
                    const SizedBox(height: 14),
                    _field(
                      'Invoice terms',
                      'invoiceTerms',
                      max: 1000,
                      lines: 2,
                    ),
                    if (widget.shop != null) ...[
                      const SizedBox(height: 28),
                      Text(
                        'Seller notes',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Internal notes for your seller team.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _note,
                        maxLines: 3,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          labelText: 'New note',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _pair(
                        wide,
                        DropdownButtonFormField<String>(
                          initialValue: _ticketStatus,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'open',
                              child: Text('Open'),
                            ),
                            DropdownMenuItem(
                              value: 'in_progress',
                              child: Text('In progress'),
                            ),
                            DropdownMenuItem(
                              value: 'resolved',
                              child: Text('Resolved'),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _ticketStatus = value ?? 'open'),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonalIcon(
                            onPressed: _addingNote ? null : _addNote,
                            icon: const Icon(Icons.note_add_outlined),
                            label: const Text('Add note'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_notesLoading)
                        const Center(child: CircularProgressIndicator())
                      else if (_notes.isEmpty)
                        const Text('No seller notes yet.')
                      else
                        for (final note in _notes)
                          Card(
                            child: ListTile(
                              title: Text(note.note),
                              subtitle: Text(
                                '${note.authorEmail} · ${_date(note.createdAt)}',
                              ),
                              trailing: Text(_statusLabel(note.ticketStatus)),
                            ),
                          ),
                    ],
                  ],
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : widget.shop == null
                          ? 'Add customer'
                          : 'Save changes',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pair(bool wide, Widget first, Widget second) => wide
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 14),
            Expanded(child: second),
          ],
        )
      : Column(children: [first, const SizedBox(height: 14), second]);

  Widget _field(
    String label,
    String key, {
    bool required = false,
    int max = 160,
    int lines = 1,
  }) => TextFormField(
    controller: _fields[key],
    maxLines: lines,
    keyboardType: key == 'phone' ? TextInputType.phone : TextInputType.text,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: (value) {
      final trimmed = value?.trim() ?? '';
      if (required && trimmed.isEmpty) return 'Enter $label';
      if (trimmed.length > max) return 'Use $max characters or fewer';
      if (key == 'phone' &&
          (trimmed.replaceAll(RegExp(r'\D'), '').length < 7 ||
              trimmed.replaceAll(RegExp(r'\D'), '').length > 15)) {
        return 'Enter a valid phone number';
      }
      return null;
    },
  );

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }

  String _statusLabel(String status) => switch (status) {
    'in_progress' => 'In progress',
    'resolved' => 'Resolved',
    _ => 'Open',
  };
}
