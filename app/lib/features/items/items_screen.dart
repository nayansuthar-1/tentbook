import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_format.dart';
import '../../core/app_theme.dart';
import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../sync/sync_controller.dart';
import 'catalog_repository.dart';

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

class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  Future<void>? _seed;
  Stream<List<LocalItem>>? _itemsStream;
  StreamSubscription<List<LocalMasterItem>>? _mastersSubscription;
  String? _seedShop;
  String _query = '';
  String? _category;
  bool _showInactive = false;
  Map<String, String> _categories = {};

  Future<void> _prepare(String shopId) async {
    final repository = ref.read(catalogRepositoryProvider);
    await repository.seed(shopId);
    final license = ref.read(licenseControllerProvider);
    final snapshot = license.snapshot;
    if (license.online && snapshot != null) {
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: shopId,
              key: snapshot.licenseKey,
              deviceId: snapshot.deviceId,
            ),
      );
    }
  }

  @override
  void dispose() {
    _mastersSubscription?.cancel();
    super.dispose();
  }

  void _edit(LocalItem? item, String shopId, bool writable) async {
    if (!writable) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ItemDialog(shopId: shopId, item: item),
    );
    if (saved == true && mounted) {
      final license = ref.read(licenseControllerProvider);
      final snapshot = license.snapshot;
      if (license.online && snapshot != null) {
        unawaited(
          ref
              .read(syncControllerProvider.notifier)
              .run(
                shopId: shopId,
                key: snapshot.licenseKey,
                deviceId: snapshot.deviceId,
              ),
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).catalogSaved)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final license = ref.watch(licenseControllerProvider);
    final shopId = license.snapshot?.shopId;
    if (shopId == null) return const SizedBox.shrink();
    if (_seedShop != shopId) {
      _seedShop = shopId;
      final catalog = ref.read(catalogRepositoryProvider);
      _itemsStream = catalog.watch(shopId);
      _mastersSubscription?.cancel();
      _mastersSubscription = catalog.watchMasters().listen((masters) {
        if (mounted) {
          setState(
            () => _categories = {
              for (final master in masters)
                if (master.deletedAt == null) master.id: master.category,
            },
          );
        }
      });
      _seed = _prepare(shopId);
    }
    final writable = license.canWriteAt(DateTime.now().toUtc());
    return FutureBuilder<void>(
      future: _seed,
      builder: (context, ready) {
        if (ready.hasError) return Center(child: Text(strings.syncFailed));
        if (ready.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return StreamBuilder<List<LocalItem>>(
          stream: _itemsStream,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snapshot.data!;
            final categories = _categories.values.toSet().toList()..sort();
            final query = _query.trim().toLowerCase();
            final shown = all.where((item) {
              final category = _categories[item.masterItemId] ?? 'Custom';
              return (_showInactive || item.isActive) &&
                  (_category == null || category == _category) &&
                  (query.isEmpty ||
                      item.name.toLowerCase().contains(query) ||
                      category.toLowerCase().contains(query) ||
                      _categoryLabel(
                        category,
                        strings,
                      ).toLowerCase().contains(query));
            }).toList();
            return LayoutBuilder(
              builder: (context, limits) {
                final wide = limits.maxWidth >= 650;
                final columns = limits.maxWidth >= 1050 ? 3 : 2;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  strings.items,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                              ),
                              if (writable)
                                FilledButton.icon(
                                  onPressed: () =>
                                      _edit(null, shopId, writable),
                                  icon: const Icon(Icons.add),
                                  label: Text(strings.catalogAdd),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            onChanged: (value) =>
                                setState(() => _query = value),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: strings.catalogSearch,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              DropdownButton<String?>(
                                value: _category,
                                items: [
                                  DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text(strings.catalogAll),
                                  ),
                                  ...categories.map(
                                    (category) => DropdownMenuItem<String?>(
                                      value: category,
                                      child: Text(
                                        _categoryLabel(category, strings),
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem<String?>(
                                    value: 'Custom',
                                    child: Text(strings.catalogCustom),
                                  ),
                                ],
                                onChanged: (value) =>
                                    setState(() => _category = value),
                              ),
                              FilterChip(
                                label: Text(strings.catalogInactive),
                                selected: _showInactive,
                                onSelected: (value) =>
                                    setState(() => _showInactive = value),
                              ),
                              Text('${shown.length} / ${all.length}'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: shown.isEmpty
                          ? Center(child: Text(strings.catalogNoResults))
                          : wide
                          ? GridView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: 134,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 10,
                                  ),
                              itemCount: shown.length,
                              itemBuilder: (context, index) => _ItemTile(
                                item: shown[index],
                                onTap: () =>
                                    _edit(shown[index], shopId, writable),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                              itemCount: shown.length,
                              itemBuilder: (context, index) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _ItemTile(
                                  item: shown[index],
                                  onTap: () =>
                                      _edit(shown[index], shopId, writable),
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item, required this.onTap});
  final LocalItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _ItemImage(path: item.imagePath),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${strings.catalogStock}: ${item.stockQuantity} ${item.unit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppFormat.rupees(item.rateRupees)} / '
                      '${item.pricingMode == 'per_day' ? strings.catalogPerDay : strings.catalogPerEvent}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!item.isActive)
                      Text(
                        strings.catalogInactive,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemImage extends StatelessWidget {
  const _ItemImage({this.path});
  final String? path;

  @override
  Widget build(BuildContext context) {
    final value = path;
    if (value == null) return const Icon(Icons.inventory_2_outlined, size: 48);
    if (value.startsWith('data:image/') && value.contains(';base64,')) {
      try {
        return Image.memory(
          base64Decode(value.split(';base64,').last),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: 176,
          cacheHeight: 176,
        );
      } catch (_) {
        return const Icon(Icons.broken_image_outlined);
      }
    }
    return Image.asset(
      value,
      fit: BoxFit.cover,
      cacheWidth: 176,
      cacheHeight: 176,
      errorBuilder: (_, _, _) => const Icon(Icons.inventory_2_outlined),
    );
  }
}

class _ItemDialog extends ConsumerStatefulWidget {
  const _ItemDialog({required this.shopId, this.item});
  final String shopId;
  final LocalItem? item;

  @override
  ConsumerState<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends ConsumerState<_ItemDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _unit = TextEditingController(text: widget.item?.unit ?? 'piece');
  late final _stock = TextEditingController(
    text: '${widget.item?.stockQuantity ?? 0}',
  );
  late final _rate = TextEditingController(
    text: '${widget.item?.rateRupees ?? 0}',
  );
  late final _loss = TextEditingController(
    text: '${widget.item?.lossChargeRupees ?? 0}',
  );
  late String _mode = widget.item?.pricingMode ?? 'per_event';
  String? _image;
  bool _busy = false;

  @override
  void dispose() {
    for (final control in [_name, _unit, _stock, _rate, _loss]) {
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

  Future<void> _save({bool? active}) async {
    if (_busy || !_form.currentState!.validate()) return;
    final strings = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(catalogRepositoryProvider)
          .save(
            widget.shopId,
            id: widget.item?.id,
            masterItemId: widget.item?.masterItemId,
            name: _name.text,
            unit: _unit.text,
            stockQuantity: int.parse(_stock.text),
            pricingMode: _mode,
            rateRupees: int.parse(_rate.text),
            lossChargeRupees: int.parse(_loss.text),
            imagePath: _image,
            isActive: active ?? widget.item?.isActive ?? true,
          );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.catalogInvalid)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? AppLocalizations.of(context).catalogInvalid
      : null;
  String? _number(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed < 0 || parsed > 1000000000
        ? AppLocalizations.of(context).catalogInvalid
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.item == null
                      ? strings.catalogAdd
                      : strings.catalogEdit,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Center(
                  child: SizedBox(
                    width: 110,
                    height: 90,
                    child: _ItemImage(path: _image ?? widget.item?.imagePath),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(strings.chooseLogo),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(strings.takePhoto),
                    ),
                  ],
                ),
                TextFormField(
                  controller: _name,
                  maxLength: 160,
                  decoration: InputDecoration(labelText: strings.catalogName),
                  validator: _required,
                ),
                TextFormField(
                  controller: _unit,
                  maxLength: 40,
                  decoration: InputDecoration(labelText: strings.catalogUnit),
                  validator: _required,
                ),
                TextFormField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.catalogStock),
                  validator: (value) {
                    final error = _number(value);
                    return error == null && int.parse(value!) > 1000000
                        ? strings.catalogInvalid
                        : error;
                  },
                ),
                TextFormField(
                  controller: _rate,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.catalogRate),
                  validator: _number,
                ),
                TextFormField(
                  controller: _loss,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.catalogLoss),
                  validator: _number,
                ),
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
                  onChanged: (value) => setState(() => _mode = value!),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(strings.catalogSave),
                    ),
                    if (widget.item != null)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _save(active: !widget.item!.isActive),
                        child: Text(
                          widget.item!.isActive
                              ? strings.catalogDeactivate
                              : strings.catalogReactivate,
                        ),
                      ),
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: Text(strings.cancel),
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
