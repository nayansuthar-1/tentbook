import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../onboarding/license_controller.dart';
import '../profile/profile_repository.dart';
import '../bookings/booking_item_repository.dart';
import 'dispatch_repository.dart';

class DispatchScreen extends ConsumerStatefulWidget {
  const DispatchScreen({super.key, required this.booking});
  final LocalBooking booking;

  @override
  ConsumerState<DispatchScreen> createState() => _DispatchScreenState();
}

class _DispatchData {
  const _DispatchData(
    this.owner,
    this.lines,
    this.names,
    this.record,
    this.counted,
  );
  final String owner;
  final List<LocalBookingItem> lines;
  final Map<String, String> names;
  final LocalDispatchRecord? record;
  final List<LocalDispatchLine> counted;
}

class _DispatchScreenState extends ConsumerState<DispatchScreen> {
  final _recipient = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _counts = <String, int>{};
  late final Future<_DispatchData> _data;
  String? _photo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_DispatchData> _load() async {
    final shopId = widget.booking.shopId;
    final database = ref.read(appDatabaseProvider);
    final profile = await ref.read(profileRepositoryProvider).load(shopId);
    final lines = await ref
        .read(bookingItemRepositoryProvider)
        .watchLines(shopId, widget.booking.id)
        .first;
    final items = await (database.select(
      database.localItems,
    )..where((t) => t.shopId.equals(shopId))).get();
    final record = await ref
        .read(dispatchRepositoryProvider)
        .forBooking(shopId, widget.booking.id);
    if (record != null) {
      _recipient.text = record.customerRepresentative ?? '';
    }
    final counted = record == null
        ? <LocalDispatchLine>[]
        : await ref.read(dispatchRepositoryProvider).lines(shopId, record.id);
    return _DispatchData(
      profile?.ownerName ?? '',
      lines,
      {for (final item in items) item.id: item.name},
      record,
      counted,
    );
  }

  @override
  void dispose() {
    _recipient.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final strings = AppLocalizations.of(context);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 512 * 1024) throw const FormatException();
      final jpeg = bytes.length > 3 && bytes[0] == 0xff && bytes[1] == 0xd8;
      final png = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
      if (!jpeg && !png) throw const FormatException();
      if (mounted) {
        setState(
          () => _photo =
              'data:image/${jpeg ? 'jpeg' : 'png'};base64,${base64Encode(bytes)}',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.dispatchPhotoLarge)));
      }
    }
  }

  Future<void> _save(_DispatchData data) async {
    final strings = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    final counts = [
      for (final line in data.lines)
        if ((_counts[line.id] ?? line.quantity) > 0)
          DispatchCount(line.id, _counts[line.id] ?? line.quantity),
    ];
    if (counts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.dispatchNeedItems)));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(dispatchRepositoryProvider)
          .dispatch(
            widget.booking.shopId,
            widget.booking.id,
            representative: _recipient.text,
            counts: counts,
            proofImagePath: _photo,
            canWrite: ref
                .read(licenseControllerProvider)
                .canWriteAt(DateTime.now().toUtc()),
          );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.dispatchFailed)));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final writable = ref
        .watch(licenseControllerProvider)
        .canWriteAt(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(title: Text(strings.dispatchChecklist)),
      body: FutureBuilder<_DispatchData>(
        future: _data,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          final record = data.record;
          final readOnly = record != null || !writable;
          final counted = {
            for (final line in data.counted) line.bookingItemId: line.quantity,
          };
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.booking.venue ?? widget.booking.eventStartDate,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${strings.dispatchStaff}: ${record?.staffName ?? data.owner}',
                        ),
                        if (record != null)
                          Text(
                            '${strings.dispatchTime}: ${record.dispatchedAt.toLocal()}',
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  strings.dispatchCountHint,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                for (final line in data.lines)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  line.oneOffName ??
                                      data.names[line.itemId] ??
                                      strings.bookingItems,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  '${strings.bookingQuantity}: ${line.quantity} ${line.unit}',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 90,
                            child: TextFormField(
                              key: ValueKey(line.id),
                              initialValue:
                                  '${counted[line.id] ?? line.quantity}',
                              enabled: !readOnly,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: InputDecoration(
                                labelText: strings.dispatchCount,
                              ),
                              onChanged: (value) =>
                                  _counts[line.id] = int.tryParse(value) ?? -1,
                              validator: (value) {
                                final count = int.tryParse(value ?? '');
                                return count == null ||
                                        count < 0 ||
                                        count > line.quantity
                                    ? strings.dispatchInvalidCount
                                    : null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _recipient,
                  readOnly: readOnly,
                  maxLength: 160,
                  decoration: InputDecoration(
                    labelText: strings.dispatchRecipient,
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? strings.dispatchRecipientRequired
                      : null,
                ),
                if (record != null) Text(record.customerRepresentative ?? ''),
                const SizedBox(height: 8),
                if (!readOnly)
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pick(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(strings.dispatchTakePhoto),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(strings.dispatchChoosePhoto),
                      ),
                      if (_photo != null)
                        TextButton(
                          onPressed: () => setState(() => _photo = null),
                          child: Text(strings.dispatchRemovePhoto),
                        ),
                    ],
                  ),
                if (_photo != null || record?.proofImagePath != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Image.memory(
                      base64Decode(
                        (_photo ?? record!.proofImagePath!).split(',').last,
                      ),
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                  ),
                if (!readOnly)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: FilledButton.icon(
                      onPressed:
                          _saving || data.lines.isEmpty || data.owner.isEmpty
                          ? null
                          : () => _save(data),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: Text(strings.dispatchComplete),
                    ),
                  ),
                if (data.lines.isEmpty) Text(strings.dispatchNeedItems),
              ],
            ),
          );
        },
      ),
    );
  }
}
