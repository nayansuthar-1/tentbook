import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../data/admin_api.dart';

class AdminToolsScreen extends StatefulWidget {
  const AdminToolsScreen({
    super.key,
    required this.repository,
    required this.user,
  });
  final AdminRepository repository;
  final AdminUser user;

  @override
  State<AdminToolsScreen> createState() => _AdminToolsScreenState();
}

class _AdminToolsScreenState extends State<AdminToolsScreen> {
  late Future<List<SupportTicket>> _tickets = widget.repository.listTickets();
  late Future<List<MasterCatalogItem>> _catalog = widget.repository
      .listCatalog();
  late Future<List<AppVersionRule>> _versions = widget.repository
      .listVersions();
  late Future<List<SellerAnnouncement>> _announcements = widget.repository
      .listAnnouncements();
  late Future<List<AdminAuditEntry>> _audit = widget.user.canCreateShop
      ? widget.repository.listAudit()
      : Future.value([]);
  String? _ticketStatus;
  String _catalogQuery = '';
  int _auditPage = 1;

  void _error(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error.toString())));
  }

  Future<void> _saveTicket(SupportTicket ticket) async {
    final values = await showDialog<(String, String)>(
      context: context,
      builder: (context) => _TicketDialog(ticket: ticket),
    );
    if (values == null) return;
    try {
      await widget.repository.addNote(ticket.shopId, values.$1, values.$2);
      if (mounted) {
        setState(
          () => _tickets = widget.repository.listTickets(status: _ticketStatus),
        );
      }
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _editCatalog(MasterCatalogItem? item) async {
    if (!widget.user.canCreateShop) return;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _CatalogDialog(item: item),
    );
    if (values == null) return;
    try {
      if (item == null) {
        await widget.repository.createCatalogItem(values);
      } else {
        await widget.repository.updateCatalogItem(item.id, values);
      }
      if (mounted) setState(() => _catalog = widget.repository.listCatalog());
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _archiveCatalog(MasterCatalogItem item) async {
    if (!item.archived) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Archive ${item.name}?'),
          content: const Text(
            'Shops keep their existing item and booking history.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      await widget.repository.setCatalogArchived(
        item.id,
        archived: !item.archived,
      );
      if (mounted) setState(() => _catalog = widget.repository.listCatalog());
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _editVersion(String platform, AppVersionRule? rule) async {
    if (!widget.user.canCreateShop) return;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _VersionDialog(platform: platform, rule: rule),
    );
    if (values == null) return;
    try {
      await widget.repository.saveVersion(platform, values);
      if (mounted) setState(() => _versions = widget.repository.listVersions());
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _editAnnouncement(SellerAnnouncement? item) async {
    if (!widget.user.canCreateShop) return;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) =>
          _AnnouncementDialog(repository: widget.repository, item: item),
    );
    if (values == null) return;
    try {
      await widget.repository.saveAnnouncement(item?.id, values);
      if (mounted) {
        setState(() => _announcements = widget.repository.listAnnouncements());
      }
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _archiveAnnouncement(SellerAnnouncement item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive announcement?'),
        content: Text(item.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.archiveAnnouncement(item.id);
      if (mounted) {
        setState(() => _announcements = widget.repository.listAnnouncements());
      }
    } catch (error) {
      _error(error);
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 5,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Admin tools',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'Support'),
            Tab(text: 'Catalog'),
            Tab(text: 'Versions'),
            Tab(text: 'Announcements'),
            Tab(text: 'Audit'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              _supportTab(),
              _catalogTab(),
              _versionsTab(),
              _announcementsTab(),
              _auditTab(),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _supportTab() => FutureBuilder<List<SupportTicket>>(
    future: _tickets,
    builder: (context, snapshot) => _list(
      context,
      snapshot,
      header: Wrap(
        spacing: 8,
        children: [
          for (final (label, value) in [
            ('All', null),
            ('Open', 'open'),
            ('In progress', 'in_progress'),
            ('Resolved', 'resolved'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _ticketStatus == value,
              onSelected: (_) => setState(() {
                _ticketStatus = value;
                _tickets = widget.repository.listTickets(status: value);
              }),
            ),
        ],
      ),
      empty: 'No support tickets match this filter.',
      items: (tickets) => [
        for (final ticket in tickets)
          Card(
            child: ListTile(
              title: Text(ticket.shopName),
              subtitle: Text(
                '${ticket.note}\n${ticket.authorEmail} · ${_date(ticket.createdAt)}'
                '\n${ticket.bookingsCount} bookings · App ${ticket.lastAppVersion ?? 'unknown'}'
                ' · Sync ${ticket.lastSyncAt == null ? 'never' : _date(ticket.lastSyncAt!)}',
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.edit_note_rounded),
              onTap: () => _saveTicket(ticket),
            ),
          ),
      ],
      refresh: () => setState(
        () => _tickets = widget.repository.listTickets(status: _ticketStatus),
      ),
    ),
  );

  Widget _catalogTab() => FutureBuilder<List<MasterCatalogItem>>(
    future: _catalog,
    builder: (context, snapshot) => _list(
      context,
      snapshot,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.user.canCreateShop)
                FilledButton.icon(
                  onPressed: () => _editCatalog(null),
                  icon: const Icon(Icons.add),
                  label: const Text('Add master item'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search master items',
            ),
            onChanged: (value) =>
                setState(() => _catalogQuery = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Text(
            'Changes to defaults do not overwrite a shop’s own rates or booked prices.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AdminTheme.muted),
          ),
        ],
      ),
      empty: 'No master items found.',
      items: (items) => [
        for (final item in items.where(
          (item) => '${item.name} ${item.category}'.toLowerCase().contains(
            _catalogQuery,
          ),
        ))
          Card(
            child: ListTile(
              title: Text(
                item.name,
                style: item.archived
                    ? TextStyle(color: AdminTheme.muted)
                    : null,
              ),
              subtitle: Text(
                '${item.category} · ${item.unit} · ₹${item.defaultRateRupees} / ${item.defaultPricingMode == 'per_day' ? 'day' : 'event'}${item.archived ? ' · Archived' : ''}',
              ),
              trailing: widget.user.canCreateShop
                  ? PopupMenuButton<String>(
                      tooltip: 'Item actions',
                      onSelected: (value) => value == 'edit'
                          ? _editCatalog(item)
                          : _archiveCatalog(item),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'archive',
                          child: Text(item.archived ? 'Restore' : 'Archive'),
                        ),
                      ],
                    )
                  : null,
              onTap: widget.user.canCreateShop
                  ? () => _editCatalog(item)
                  : null,
            ),
          ),
      ],
      refresh: () => setState(() => _catalog = widget.repository.listCatalog()),
    ),
  );

  Widget _versionsTab() => FutureBuilder<List<AppVersionRule>>(
    future: _versions,
    builder: (context, snapshot) => _list(
      context,
      snapshot,
      header: Text(
        'Minimum versions are checked when licensed devices connect.',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: AdminTheme.muted),
      ),
      empty: 'No version rules configured.',
      items: (rules) => [
        for (final platform in ['android', 'web', 'ios'])
          Builder(
            builder: (context) {
              final matching = rules.where((rule) => rule.platform == platform);
              final rule = matching.isEmpty ? null : matching.first;
              return Card(
                child: ListTile(
                  title: Text(
                    '${platform[0].toUpperCase()}${platform.substring(1)} · ${rule?.minimumVersion ?? 'Not set'}',
                  ),
                  subtitle: Text(
                    rule?.forceUpdateMessage ?? 'No minimum version rule.',
                  ),
                  trailing: widget.user.canCreateShop
                      ? const Icon(Icons.edit_outlined)
                      : null,
                  onTap: widget.user.canCreateShop
                      ? () => _editVersion(platform, rule)
                      : null,
                ),
              );
            },
          ),
      ],
      refresh: () =>
          setState(() => _versions = widget.repository.listVersions()),
    ),
  );

  Widget _announcementsTab() => FutureBuilder<List<SellerAnnouncement>>(
    future: _announcements,
    builder: (context, snapshot) => _list(
      context,
      snapshot,
      header: widget.user.canCreateShop
          ? Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => _editAnnouncement(null),
                icon: const Icon(Icons.add),
                label: const Text('New announcement'),
              ),
            )
          : const Text('Published announcements'),
      empty: 'No announcements yet.',
      items: (items) => [
        for (final item in items)
          Card(
            child: ListTile(
              title: Text(item.title),
              subtitle: Text(
                '${item.body}\n${item.deletedAt != null
                    ? 'Archived'
                    : item.startsAt.isAfter(DateTime.now())
                    ? 'Scheduled'
                    : item.endsAt != null && item.endsAt!.isBefore(DateTime.now())
                    ? 'Ended'
                    : 'Active'} · ${item.shopIds.isEmpty ? 'All shops' : '${item.shopIds.length} shops'} · ${_date(item.startsAt)}',
              ),
              isThreeLine: true,
              trailing: widget.user.canCreateShop && item.deletedAt == null
                  ? PopupMenuButton<String>(
                      tooltip: 'Announcement actions',
                      onSelected: (value) => value == 'edit'
                          ? _editAnnouncement(item)
                          : _archiveAnnouncement(item),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'archive', child: Text('Archive')),
                      ],
                    )
                  : null,
            ),
          ),
      ],
      refresh: () => setState(
        () => _announcements = widget.repository.listAnnouncements(),
      ),
    ),
  );

  Widget _auditTab() {
    if (!widget.user.canCreateShop) {
      return const Center(
        child: Text('Audit review is available to super admins.'),
      );
    }
    return FutureBuilder<List<AdminAuditEntry>>(
      future: _audit,
      builder: (context, snapshot) => _list(
        context,
        snapshot,
        header: Text(
          'Recent admin actions · page $_auditPage',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        empty: 'No audit entries on this page.',
        items: (items) => [
          for (final item in items)
            Card(
              child: ListTile(
                title: Text(item.action),
                subtitle: Text(
                  '${item.adminEmail}${item.shopName == null ? '' : ' · ${item.shopName}'}\n${_date(item.occurredAt)}',
                ),
                isThreeLine: true,
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Previous audit page',
                onPressed: _auditPage <= 1
                    ? null
                    : () => setState(() {
                        _auditPage--;
                        _audit = widget.repository.listAudit(page: _auditPage);
                      }),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next audit page',
                onPressed: items.length < 50
                    ? null
                    : () => setState(() {
                        _auditPage++;
                        _audit = widget.repository.listAudit(page: _auditPage);
                      }),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
        refresh: () => setState(
          () => _audit = widget.repository.listAudit(page: _auditPage),
        ),
      ),
    );
  }

  Widget _list<T>(
    BuildContext context,
    AsyncSnapshot<List<T>> snapshot, {
    required Widget header,
    required String empty,
    required List<Widget> Function(List<T>) items,
    required VoidCallback refresh,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                Expanded(child: header),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(snapshot.error.toString()),
                ),
              )
            else if (!snapshot.hasData)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (items(snapshot.data!).isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(empty),
                ),
              )
            else
              ...items(snapshot.data!),
          ],
        ),
      ),
    );
  }

  String _date(DateTime date) =>
      DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());
}

class _CatalogDialog extends StatefulWidget {
  const _CatalogDialog({this.item});
  final MasterCatalogItem? item;
  @override
  State<_CatalogDialog> createState() => _CatalogDialogState();
}

class _CatalogDialogState extends State<_CatalogDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _category = TextEditingController(
    text: widget.item?.category ?? '',
  );
  late final _unit = TextEditingController(text: widget.item?.unit ?? 'piece');
  late final _rate = TextEditingController(
    text: '${widget.item?.defaultRateRupees ?? 0}',
  );
  late final _sort = TextEditingController(
    text: '${widget.item?.sortOrder ?? 1000}',
  );
  late String _mode = widget.item?.defaultPricingMode ?? 'per_event';
  late String? _image = widget.item?.imagePath;
  @override
  void dispose() {
    for (final c in [_name, _category, _unit, _rate, _sort]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.item == null ? 'Add master item' : 'Edit master item'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _text(_name, 'Name', 160),
              const SizedBox(height: 10),
              _text(_category, 'Category', 80),
              const SizedBox(height: 10),
              _text(_unit, 'Unit', 40),
              const SizedBox(height: 10),
              _number(_rate, 'Default rate (₹)', 1000000000),
              const SizedBox(height: 10),
              _number(_sort, 'Sort order', 1000000),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _mode,
                decoration: const InputDecoration(labelText: 'Pricing mode'),
                items: const [
                  DropdownMenuItem(
                    value: 'per_event',
                    child: Text('Per event'),
                  ),
                  DropdownMenuItem(value: 'per_day', child: Text('Per day')),
                ],
                onChanged: (value) => setState(() => _mode = value ?? _mode),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _image ?? '',
                decoration: const InputDecoration(labelText: 'Illustration'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('None')),
                  for (final category in [
                    'catering',
                    'cooking',
                    'decor',
                    'electrical',
                    'flooring',
                    'lighting',
                    'seating',
                    'sound',
                    'stage',
                    'tables',
                    'tent',
                  ])
                    DropdownMenuItem(
                      value: 'assets/catalog/$category.png',
                      child: Text(category),
                    ),
                ],
                onChanged: (value) => setState(() => _image = value),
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
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, <String, dynamic>{
            'name': _name.text.trim(),
            'category': _category.text.trim(),
            'unit': _unit.text.trim(),
            'defaultRateRupees': int.parse(_rate.text.trim()),
            'defaultPricingMode': _mode,
            'imagePath': _image?.isEmpty == true ? null : _image,
            'sortOrder': int.parse(_sort.text.trim()),
          });
        },
        child: const Text('Save'),
      ),
    ],
  );

  Widget _text(TextEditingController controller, String label, int max) =>
      TextFormField(
        controller: controller,
        maxLength: max,
        decoration: InputDecoration(labelText: label),
        validator: (value) =>
            (value?.trim().isNotEmpty ?? false) ? null : 'Required',
      );
  Widget _number(TextEditingController controller, String label, int max) =>
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          final n = int.tryParse(value?.trim() ?? '');
          return n != null && n >= 0 && n <= max ? null : 'Enter 0 to $max';
        },
      );
}

class _AnnouncementDialog extends StatefulWidget {
  const _AnnouncementDialog({required this.repository, this.item});
  final AdminRepository repository;
  final SellerAnnouncement? item;
  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _body = TextEditingController(text: widget.item?.body ?? '');
  late DateTime _start = widget.item?.startsAt.toLocal() ?? DateTime.now();
  late DateTime? _end = widget.item?.endsAt?.toLocal();
  late final Set<String> _targets = {...?widget.item?.shopIds};
  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _addShop() async {
    final selected = await showDialog<Shop>(
      context: context,
      builder: (context) => _ShopSearchDialog(repository: widget.repository),
    );
    if (selected != null && mounted) setState(() => _targets.add(selected.id));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.item == null ? 'New announcement' : 'Edit announcement'),
    content: SizedBox(
      width: 520,
      height: MediaQuery.sizeOf(context).height * .65,
      child: Form(
        key: _form,
        child: ListView(
          children: [
            TextFormField(
              controller: _title,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (value) =>
                  (value?.trim().isNotEmpty ?? false) ? null : 'Required',
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _body,
              maxLength: 4000,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Message'),
              validator: (value) =>
                  (value?.trim().isNotEmpty ?? false) ? null : 'Required',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final value = await _pick(_start);
                if (value != null) setState(() => _start = value);
              },
              icon: const Icon(Icons.schedule),
              label: Text('Starts ${_format(_start)}'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final value = await _pick(
                        _end ?? _start.add(const Duration(days: 7)),
                      );
                      if (value != null) setState(() => _end = value);
                    },
                    icon: const Icon(Icons.event),
                    label: Text(
                      _end == null ? 'No end date' : 'Ends ${_format(_end!)}',
                    ),
                  ),
                ),
                if (_end != null)
                  IconButton(
                    tooltip: 'Remove end date',
                    onPressed: () => setState(() => _end = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              _targets.isEmpty
                  ? 'Audience: all shops'
                  : 'Audience: ${_targets.length} selected shops',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in _targets)
                  InputChip(
                    label: Text(id.substring(0, 8)),
                    tooltip: id,
                    onDeleted: () => setState(() => _targets.remove(id)),
                  ),
              ],
            ),
            TextButton.icon(
              onPressed: _addShop,
              icon: const Icon(Icons.add),
              label: const Text('Add target shop'),
            ),
            if (_targets.isNotEmpty)
              TextButton(
                onPressed: () => setState(_targets.clear),
                child: const Text('Send to all shops'),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          if (_end != null && !_end!.isAfter(_start)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('End must follow start.')),
            );
            return;
          }
          Navigator.pop(context, <String, dynamic>{
            'title': _title.text.trim(),
            'body': _body.text.trim(),
            'startsAt': _start.toUtc().toIso8601String(),
            'endsAt': _end?.toUtc().toIso8601String(),
            'shopIds': _targets.toList(),
          });
        },
        child: const Text('Save'),
      ),
    ],
  );

  String _format(DateTime value) =>
      DateFormat('d MMM yyyy, h:mm a').format(value);
}

class _ShopSearchDialog extends StatefulWidget {
  const _ShopSearchDialog({required this.repository});
  final AdminRepository repository;
  @override
  State<_ShopSearchDialog> createState() => _ShopSearchDialogState();
}

class _ShopSearchDialogState extends State<_ShopSearchDialog> {
  final _query = TextEditingController();
  late Future<ShopPage> _result = widget.repository.listShops();
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Choose a shop'),
    content: SizedBox(
      width: 440,
      height: 420,
      child: Column(
        children: [
          TextField(
            controller: _query,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Search shop, owner or phone',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search',
                onPressed: _search,
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<ShopPage>(
              future: _result,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.data!.shops.isEmpty) {
                  return const Center(child: Text('No matching shops.'));
                }
                return ListView(
                  children: [
                    for (final shop in snapshot.data!.shops)
                      ListTile(
                        title: Text(shop.shopName),
                        subtitle: Text(shop.ownerName),
                        onTap: () => Navigator.pop(context, shop),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
  void _search() => setState(
    () => _result = widget.repository.listShops(query: _query.text.trim()),
  );
}

class _TicketDialog extends StatefulWidget {
  const _TicketDialog({required this.ticket});
  final SupportTicket ticket;
  @override
  State<_TicketDialog> createState() => _TicketDialogState();
}

class _TicketDialogState extends State<_TicketDialog> {
  final _note = TextEditingController();
  late String _status = widget.ticket.status;
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.ticket.shopName),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _note,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'New support note'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _status,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Ticket status'),
            items: const [
              DropdownMenuItem(value: 'open', child: Text('Open')),
              DropdownMenuItem(
                value: 'in_progress',
                child: Text('In progress'),
              ),
              DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
            ],
            onChanged: (value) => setState(() => _status = value ?? _status),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_note.text.trim().isNotEmpty) {
            Navigator.pop(context, (_note.text.trim(), _status));
          }
        },
        child: const Text('Save update'),
      ),
    ],
  );
}

class _VersionDialog extends StatefulWidget {
  const _VersionDialog({required this.platform, this.rule});
  final String platform;
  final AppVersionRule? rule;
  @override
  State<_VersionDialog> createState() => _VersionDialogState();
}

class _VersionDialogState extends State<_VersionDialog> {
  final _form = GlobalKey<FormState>();
  late final _version = TextEditingController(
    text: widget.rule?.minimumVersion ?? '1.0.0',
  );
  late final _message = TextEditingController(
    text:
        widget.rule?.forceUpdateMessage ??
        'Please update TentBook to continue.',
  );
  @override
  void dispose() {
    _version.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      '${widget.platform[0].toUpperCase()}${widget.platform.substring(1)} minimum version',
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _version,
              decoration: const InputDecoration(labelText: 'Minimum version'),
              validator: (value) =>
                  RegExp(
                    r'^\d{1,5}\.\d{1,5}\.\d{1,5}$',
                  ).hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Use a version such as 1.2.3',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _message,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Update message'),
              validator: (value) => (value?.trim().isNotEmpty ?? false)
                  ? null
                  : 'Enter a message',
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, <String, dynamic>{
              'minimumVersion': _version.text.trim(),
              'forceUpdateMessage': _message.text.trim(),
            });
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
