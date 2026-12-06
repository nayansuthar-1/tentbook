import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../items/catalog_repository.dart';
import '../onboarding/license_controller.dart';
import '../sync/sync_controller.dart';
import 'booking_item_repository.dart';

String _categoryLabel(String category, AppLocalizations strings) =>
    switch (category) {
      'Seating' => strings.catalogSeating,
      'Tables' => strings.catalogTables,
      'Tent' => strings.catalogTent,
      'Flooring' => strings.catalogFlooring,
      'Stage' => strings.catalogStage,
      'Lighting' => strings.catalogLighting,
      'Electrical' => strings.catalogElectrical,
      'Catering' => strings.catalogCatering,
      'Cooking' => strings.catalogCooking,
      'Sound' => strings.catalogSound,
      'Decor' => strings.catalogDecor,
      _ => strings.catalogCustom,
    };

class BookingItemsScreen extends ConsumerStatefulWidget {
  const BookingItemsScreen({super.key, required this.booking});
  final LocalBooking booking;

  @override
  ConsumerState<BookingItemsScreen> createState() => _BookingItemsScreenState();
}

class _BookingItemsScreenState extends ConsumerState<BookingItemsScreen> {
  Future<void>? _ready;
  Map<String, String> _categories = {};
  String? _category;
  String _query = '';
  late final Stream<List<LocalItem>> _catalog;
  late final Stream<List<LocalBookingItem>> _lines;
  late final Stream<Map<String, int>> _availability;

  @override
  void initState() {
    super.initState();
    final booking = widget.booking;
    final repository = ref.read(bookingItemRepositoryProvider);
    _ready = _prepare();
    _catalog = ref.read(catalogRepositoryProvider).watch(booking.shopId);
    _lines = repository.watchLines(booking.shopId, booking.id);
    _availability = repository.watchAvailability(
      booking.shopId,
      booking.eventStartDate,
      booking.eventEndDate,
      excludingBookingId: booking.id,
    );
  }

  Future<void> _prepare() async {
    await ref.read(catalogRepositoryProvider).seed(widget.booking.shopId);
    final database = ref.read(bookingItemRepositoryProvider).database;
    final masters = await database.select(database.localMasterItems).get();
    if (mounted) {
      setState(
        () => _categories = {
          for (final master in masters) master.id: master.category,
        },
      );
    }
  }

  void _sync() {
    final license = ref.read(licenseControllerProvider);
    final snapshot = license.snapshot;
    if (license.online && snapshot != null) {
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: snapshot.shopId,
              key: snapshot.licenseKey,
              deviceId: snapshot.deviceId,
            ),
      );
    }
  }

  Future<void> _editCatalog(
    LocalItem item,
    int? existingQuantity,
    int available,
  ) async {
    if (!ref
        .read(licenseControllerProvider)
        .canWriteAt(DateTime.now().toUtc())) {
      return;
    }
    final strings = AppLocalizations.of(context);
    final quantity = await showDialog<int>(
      context: context,
      builder: (_) => _QuantityDialog(
        item: item,
        existingQuantity: existingQuantity,
        available: available,
        confirmed: widget.booking.status == 'confirmed',
      ),
    );
    if (quantity == null) return;
    try {
      await ref
          .read(bookingItemRepositoryProvider)
          .saveCatalog(
            widget.booking.shopId,
            widget.booking.id,
            item.id,
            quantity,
          );
      _sync();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingItemSaved)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingItemInvalid)));
      }
    }
  }

  Future<void> _editOneOff([LocalBookingItem? existing]) async {
    if (!ref
        .read(licenseControllerProvider)
        .canWriteAt(DateTime.now().toUtc())) {
      return;
    }
    final strings = AppLocalizations.of(context);
    final result = await showDialog<_OneOffValue>(
      context: context,
      builder: (_) => _OneOffDialog(existing: existing),
    );
    if (result == null) return;
    try {
      if (result.saveToCatalog) {
        final itemId = await ref
            .read(catalogRepositoryProvider)
            .save(
              widget.booking.shopId,
              name: result.name,
              unit: result.unit,
              stockQuantity: result.quantity,
              pricingMode: result.pricingMode,
              rateRupees: result.rateRupees,
              lossChargeRupees: result.lossChargeRupees,
              imagePath: result.imagePath,
            );
        await ref
            .read(bookingItemRepositoryProvider)
            .saveCatalog(
              widget.booking.shopId,
              widget.booking.id,
              itemId,
              result.quantity,
            );
      } else {
        await ref
            .read(bookingItemRepositoryProvider)
            .saveOneOff(
              widget.booking.shopId,
              widget.booking.id,
              id: existing?.id,
              name: result.name,
              imagePath: result.imagePath,
              unit: result.unit,
              quantity: result.quantity,
              rateRupees: result.rateRupees,
              lossChargeRupees: result.lossChargeRupees,
              pricingMode: result.pricingMode,
            );
      }
      _sync();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingItemSaved)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.bookingItemInvalid)));
      }
    }
  }

  Future<void> _remove(LocalBookingItem line) async {
    try {
      await ref
          .read(bookingItemRepositoryProvider)
          .remove(widget.booking.shopId, line.id);
      _sync();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).bookingItemInvalid),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final writable =
        license.canWriteAt(DateTime.now().toUtc()) &&
        ['draft', 'confirmed'].contains(widget.booking.status);
    return Scaffold(
      appBar: AppBar(title: Text(strings.bookingItems)),
      body: FutureBuilder<void>(
        future: _ready,
        builder: (context, ready) {
          if (ready.hasError) return Center(child: Text(strings.syncFailed));
          if (ready.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return StreamBuilder<List<LocalItem>>(
            stream: _catalog,
            builder: (context, catalogSnapshot) => StreamBuilder<List<LocalBookingItem>>(
              stream: _lines,
              builder: (context, lineSnapshot) => StreamBuilder<Map<String, int>>(
                stream: _availability,
                builder: (context, availabilitySnapshot) {
                  if (!catalogSnapshot.hasData ||
                      !lineSnapshot.hasData ||
                      !availabilitySnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final catalog = catalogSnapshot.data!;
                  final lines = lineSnapshot.data!;
                  final available = availabilitySnapshot.data!;
                  final itemsById = {for (final item in catalog) item.id: item};
                  final selectedByItem = {
                    for (final line in lines)
                      if (line.itemId != null) line.itemId!: line,
                  };
                  final shortages = [
                    for (final line in lines)
                      if (line.itemId != null &&
                          line.quantity > (available[line.itemId] ?? 0))
                        BookingShortage(
                          line.itemId!,
                          itemsById[line.itemId]?.name ?? line.itemId!,
                          line.quantity,
                          available[line.itemId] ?? 0,
                        ),
                  ];
                  final total = lines.fold<int>(
                    0,
                    (sum, line) =>
                        sum +
                        BookingItemRepository.amount(
                          line,
                          widget.booking.eventStartDate,
                          widget.booking.eventEndDate,
                        ),
                  );
                  final categories = _categories.values.toSet().toList()
                    ..sort();
                  final shown = catalog.where((item) {
                    final category = _categories[item.masterItemId] ?? 'Custom';
                    return (item.isActive ||
                            selectedByItem.containsKey(item.id)) &&
                        (_category == null || category == _category) &&
                        (_query.trim().isEmpty ||
                            item.name.toLowerCase().contains(
                              _query.trim().toLowerCase(),
                            ));
                  }).toList();
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${widget.booking.eventStartDate} – '
                                '${widget.booking.eventEndDate}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        strings.bookingSelectedItems,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      if (lines.isEmpty)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          child: Text(strings.bookingNoItems),
                                        ),
                                      for (final line in lines)
                                        ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: SizedBox(
                                            width: 44,
                                            height: 44,
                                            child: _ItemPhoto(
                                              path: line.itemId == null
                                                  ? line.oneOffImagePath
                                                  : itemsById[line.itemId]
                                                        ?.imagePath,
                                            ),
                                          ),
                                          title: Text(
                                            line.oneOffName ??
                                                itemsById[line.itemId]?.name ??
                                                strings.bookingItems,
                                          ),
                                          subtitle: Text(
                                            '${line.quantity} × '
                                            '${AppFormat.rupees(line.rateRupees)} '
                                            '· ${AppFormat.rupees(BookingItemRepository.amount(line, widget.booking.eventStartDate, widget.booking.eventEndDate))}',
                                          ),
                                          onTap: !writable
                                              ? null
                                              : line.itemId == null
                                              ? () => _editOneOff(line)
                                              : itemsById[line.itemId] == null
                                              ? null
                                              : () => _editCatalog(
                                                  itemsById[line.itemId]!,
                                                  line.quantity,
                                                  available[line.itemId] ?? 0,
                                                ),
                                          trailing: writable
                                              ? IconButton(
                                                  tooltip:
                                                      strings.bookingRemoveItem,
                                                  onPressed: () =>
                                                      _remove(line),
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                  ),
                                                )
                                              : null,
                                        ),
                                      const Divider(),
                                      Text(
                                        '${strings.bookingLineTotal}: ${AppFormat.rupees(total)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (shortages.isNotEmpty)
                                Card(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.errorContainer,
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          strings.bookingShortageWarning,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        for (final shortage in shortages)
                                          Text(
                                            '${shortage.name}: ${strings.bookingShortBy} '
                                            '${shortage.shortBy}',
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: writable
                                        ? () => _editOneOff()
                                        : null,
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: Text(strings.bookingOneOff),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                strings.bookingCatalog,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  SizedBox(
                                    width: 250,
                                    child: TextField(
                                      decoration: InputDecoration(
                                        prefixIcon: const Icon(Icons.search),
                                        labelText: strings.bookingItemSearch,
                                      ),
                                      onChanged: (value) =>
                                          setState(() => _query = value),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 190,
                                    child: DropdownButtonFormField<String?>(
                                      initialValue: _category,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: strings.catalogAll,
                                      ),
                                      items: [
                                        DropdownMenuItem(
                                          value: null,
                                          child: Text(strings.catalogAll),
                                        ),
                                        for (final category in categories)
                                          DropdownMenuItem(
                                            value: category,
                                            child: Text(
                                              _categoryLabel(category, strings),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (value) =>
                                          setState(() => _category = value),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                      if (shown.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(strings.catalogNoResults),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          sliver: SliverGrid.builder(
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 190,
                                  mainAxisExtent: 218,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                ),
                            itemCount: shown.length,
                            itemBuilder: (context, index) {
                              final item = shown[index];
                              final count = selectedByItem[item.id]?.quantity;
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: writable
                                      ? () => _editCatalog(
                                          item,
                                          count,
                                          available[item.id] ?? 0,
                                        )
                                      : null,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: Container(
                                          color: switch (index % 4) {
                                            0 => AppColors.orangeSoft,
                                            1 => AppColors.blueSoft,
                                            2 => AppColors.greenSoft,
                                            _ => AppColors.lavenderSoft,
                                          },
                                          child: _ItemPhoto(
                                            path: item.imagePath,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(
                                                context,
                                              ).textTheme.titleSmall,
                                            ),
                                            Text(
                                              '${strings.bookingAvailable}: ${available[item.id] ?? 0}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: AppColors.muted,
                                                  ),
                                            ),
                                            Text(
                                              count == null
                                                  ? AppFormat.rupees(
                                                      item.rateRupees,
                                                    )
                                                  : '${strings.bookingQuantity}: $count',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    color: AppColors.orange,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ItemPhoto extends StatelessWidget {
  const _ItemPhoto({this.path});
  final String? path;

  @override
  Widget build(BuildContext context) {
    final value = path;
    if (value == null) return const Icon(Icons.inventory_2_outlined, size: 36);
    if (value.startsWith('data:image/') && value.contains(';base64,')) {
      try {
        return Image.memory(
          base64Decode(value.split(';base64,').last),
          fit: BoxFit.cover,
          cacheWidth: 240,
          cacheHeight: 240,
          gaplessPlayback: true,
        );
      } catch (_) {
        return const Icon(Icons.broken_image_outlined);
      }
    }
    return Image.asset(
      value,
      fit: BoxFit.cover,
      cacheWidth: 240,
      cacheHeight: 240,
      errorBuilder: (_, _, _) => const Icon(Icons.inventory_2_outlined),
    );
  }
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({
    required this.item,
    required this.available,
    required this.confirmed,
    this.existingQuantity,
  });
  final LocalItem item;
  final int available;
  final int? existingQuantity;
  final bool confirmed;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final controller = TextEditingController(
    text: '${widget.existingQuantity ?? 1}',
  );
  int? get quantity => int.tryParse(controller.text.trim());

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final selected = quantity;
    final shortBy = selected == null ? 0 : selected - widget.available;
    return AlertDialog(
      title: Text(widget.item.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${strings.bookingAvailable}: ${widget.available} ${widget.item.unit}',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            decoration: InputDecoration(labelText: strings.bookingQuantity),
            onChanged: (_) => setState(() {}),
          ),
          if (shortBy > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                '${strings.bookingShortBy} $shortBy',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed:
              selected == null ||
                  selected < 1 ||
                  selected > 1000000 ||
                  (widget.confirmed && shortBy > 0)
              ? null
              : () => Navigator.pop(context, selected),
          child: Text(strings.bookingSaveItem),
        ),
      ],
    );
  }
}

class _OneOffValue {
  const _OneOffValue(
    this.name,
    this.unit,
    this.quantity,
    this.rateRupees,
    this.lossChargeRupees,
    this.pricingMode,
    this.imagePath,
    this.saveToCatalog,
  );
  final String name;
  final String unit;
  final int quantity;
  final int rateRupees;
  final int lossChargeRupees;
  final String pricingMode;
  final String? imagePath;
  final bool saveToCatalog;
}

class _OneOffDialog extends StatefulWidget {
  const _OneOffDialog({this.existing});
  final LocalBookingItem? existing;

  @override
  State<_OneOffDialog> createState() => _OneOffDialogState();
}

class _OneOffDialogState extends State<_OneOffDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.oneOffName);
  late final _unit = TextEditingController(
    text: widget.existing?.unit ?? 'piece',
  );
  late final _quantity = TextEditingController(
    text: '${widget.existing?.quantity ?? 1}',
  );
  late final _rate = TextEditingController(
    text: '${widget.existing?.rateRupees ?? 0}',
  );
  late final _loss = TextEditingController(
    text: '${widget.existing?.lossChargeRupees ?? 0}',
  );
  late String _mode = widget.existing?.pricingMode ?? 'per_event';
  late String? _image = widget.existing?.oneOffImagePath;
  bool _saveToCatalog = false;

  @override
  void dispose() {
    for (final control in [_name, _unit, _quantity, _rate, _loss]) {
      control.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 512 * 1024) throw const FormatException();
      final jpeg = bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8;
      final png = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
      if (!jpeg && !png) throw const FormatException();
      if (mounted) {
        setState(
          () => _image =
              'data:image/${jpeg ? 'jpeg' : 'png'};base64,${base64Encode(bytes)}',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).catalogPhotoLarge),
          ),
        );
      }
    }
  }

  String? _positive(String? text) {
    final value = int.tryParse(text ?? '');
    return value == null || value < 1 || value > 1000000
        ? AppLocalizations.of(context).bookingItemInvalid
        : null;
  }

  String? _rupees(String? text) {
    final value = int.tryParse(text ?? '');
    return value == null || value < 0 || value > 1000000000
        ? AppLocalizations.of(context).bookingItemInvalid
        : null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      _OneOffValue(
        _name.text.trim(),
        _unit.text.trim(),
        int.parse(_quantity.text),
        int.parse(_rate.text),
        int.parse(_loss.text),
        _mode,
        _image,
        _saveToCatalog,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.bookingOneOff,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _name,
                  maxLength: 160,
                  decoration: InputDecoration(
                    labelText: strings.bookingOneOffName,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? strings.requiredField
                      : null,
                ),
                TextFormField(
                  controller: _unit,
                  maxLength: 40,
                  decoration: InputDecoration(labelText: strings.catalogUnit),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? strings.requiredField
                      : null,
                ),
                TextFormField(
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: strings.bookingQuantity,
                  ),
                  validator: _positive,
                ),
                TextFormField(
                  controller: _rate,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: strings.catalogRate),
                  validator: _rupees,
                ),
                TextFormField(
                  controller: _loss,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: strings.catalogLoss),
                  validator: _rupees,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _mode,
                  decoration: InputDecoration(
                    labelText: strings.catalogPricing,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'per_event',
                      child: Text(strings.catalogPerEvent),
                    ),
                    DropdownMenuItem(
                      value: 'per_day',
                      child: Text(strings.catalogPerDay),
                    ),
                  ],
                  onChanged: (value) => setState(() => _mode = value ?? _mode),
                ),
                const SizedBox(height: 14),
                Text(strings.bookingPhoto),
                if (_image != null)
                  SizedBox(
                    width: 90,
                    height: 90,
                    child: _ItemPhoto(path: _image),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(strings.chooseLogo),
                    ),
                    TextButton.icon(
                      onPressed: () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(strings.takePhoto),
                    ),
                  ],
                ),
                if (widget.existing == null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _saveToCatalog,
                    onChanged: (value) =>
                        setState(() => _saveToCatalog = value ?? false),
                    title: Text(strings.bookingSaveToCatalog),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(strings.cancel),
                    ),
                    FilledButton(
                      onPressed: _save,
                      child: Text(strings.bookingSaveItem),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
