import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

final bookingItemRepositoryProvider = Provider<BookingItemRepository>(
  (ref) => BookingItemRepository(ref.watch(appDatabaseProvider)),
);

class PendingBookingItem {
  const PendingBookingItem(this.row, this.line);
  final SyncOutboxData row;
  final LocalBookingItem line;
}

class BookingShortage {
  const BookingShortage(this.itemId, this.name, this.requested, this.available);
  final String itemId;
  final String name;
  final int requested;
  final int available;
  int get shortBy => requested - available;
}

class BookingItemRepository {
  BookingItemRepository(this.database);
  final AppDatabase database;

  Stream<List<LocalBookingItem>> watchLines(String shopId, String bookingId) =>
      (database.select(database.localBookingItems)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Future<LocalBookingItem?> get(String shopId, String id) => (database.select(
    database.localBookingItems,
  )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).getSingleOrNull();

  Stream<Map<String, int>> watchAvailability(
    String shopId,
    String start,
    String end, {
    String? excludingBookingId,
  }) => database
      .customSelect(
        '''
    SELECT i.id, MAX(0, i.stock_quantity - COALESCE((
      SELECT SUM(line.quantity) FROM local_booking_items line
      JOIN local_bookings booking ON booking.id = line.booking_id
        AND booking.shop_id = line.shop_id
      WHERE line.shop_id = i.shop_id AND line.item_id = i.id
        AND line.deleted_at IS NULL AND booking.deleted_at IS NULL
        AND booking.status IN ('confirmed', 'dispatched')
        AND booking.event_start_date <= ? AND booking.event_end_date >= ?
        AND (? IS NULL OR booking.id <> ?)
    ), 0)) AS available
    FROM local_items i WHERE i.shop_id = ? AND i.deleted_at IS NULL
    ''',
        variables: [
          Variable.withString(end),
          Variable.withString(start),
          Variable.withString(excludingBookingId ?? ''),
          Variable.withString(excludingBookingId ?? ''),
          Variable.withString(shopId),
        ],
        readsFrom: {
          database.localItems,
          database.localBookingItems,
          database.localBookings,
        },
      )
      .watch()
      .map(
        (rows) => {
          for (final row in rows)
            row.read<String>('id'): row.read<int>('available'),
        },
      );

  Future<List<BookingShortage>> shortages(
    String shopId,
    String bookingId,
  ) async {
    final booking =
        await (database.select(database.localBookings)
              ..where((t) => t.shopId.equals(shopId) & t.id.equals(bookingId)))
            .getSingleOrNull();
    if (booking == null || booking.deletedAt != null) return [];
    return shortagesForDates(
      shopId,
      bookingId,
      booking.eventStartDate,
      booking.eventEndDate,
    );
  }

  Future<List<BookingShortage>> shortagesForDates(
    String shopId,
    String bookingId,
    String start,
    String end,
  ) async {
    final available = await watchAvailability(
      shopId,
      start,
      end,
      excludingBookingId: bookingId,
    ).first;
    final lines = await watchLines(shopId, bookingId).first;
    final catalog = await (database.select(
      database.localItems,
    )..where((t) => t.shopId.equals(shopId))).get();
    final names = {for (final item in catalog) item.id: item.name};
    return [
      for (final line in lines)
        if (line.itemId != null &&
            line.quantity > (available[line.itemId] ?? 0))
          BookingShortage(
            line.itemId!,
            names[line.itemId] ?? line.itemId!,
            line.quantity,
            available[line.itemId] ?? 0,
          ),
    ];
  }

  static int amount(LocalBookingItem line, String start, String end) {
    DateTime day(String value) => DateTime.utc(
      int.parse(value.substring(0, 4)),
      int.parse(value.substring(5, 7)),
      int.parse(value.substring(8, 10)),
    );
    final days = day(end).difference(day(start)).inDays + 1;
    if (days < 1) throw ArgumentError('Invalid event dates');
    return line.quantity *
        line.rateRupees *
        (line.pricingMode == 'per_day' ? days : 1);
  }

  Future<String> saveCatalog(
    String shopId,
    String bookingId,
    String itemId,
    int quantity,
  ) async {
    if (quantity < 1 || quantity > 1000000) {
      throw ArgumentError('Invalid quantity');
    }
    final item =
        await (database.select(database.localItems)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.id.equals(itemId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (item == null) throw ArgumentError('Item not found');
    final existing =
        await (database.select(database.localBookingItems)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.itemId.equals(itemId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (!item.isActive && existing == null) {
      throw StateError('Item is inactive');
    }
    return _save(
      shopId,
      bookingId,
      id: existing?.id,
      itemId: itemId,
      oneOffName: null,
      oneOffImagePath: null,
      unit: existing?.unit ?? item.unit,
      quantity: quantity,
      rateRupees: existing?.rateRupees ?? item.rateRupees,
      lossChargeRupees: existing?.lossChargeRupees ?? item.lossChargeRupees,
      pricingMode: existing?.pricingMode ?? item.pricingMode,
    );
  }

  Future<String> saveOneOff(
    String shopId,
    String bookingId, {
    String? id,
    required String name,
    String? imagePath,
    required String unit,
    required int quantity,
    required int rateRupees,
    int lossChargeRupees = 0,
    required String pricingMode,
  }) => _save(
    shopId,
    bookingId,
    id: id,
    itemId: null,
    oneOffName: name,
    oneOffImagePath: imagePath,
    unit: unit,
    quantity: quantity,
    rateRupees: rateRupees,
    lossChargeRupees: lossChargeRupees,
    pricingMode: pricingMode,
  );

  Future<String> _save(
    String shopId,
    String bookingId, {
    String? id,
    required String? itemId,
    required String? oneOffName,
    required String? oneOffImagePath,
    required String unit,
    required int quantity,
    required int rateRupees,
    required int lossChargeRupees,
    required String pricingMode,
  }) async {
    final name = oneOffName?.trim();
    if ((itemId == null &&
            (name == null || name.isEmpty || name.length > 160)) ||
        (itemId != null && name != null) ||
        unit.trim().isEmpty ||
        unit.trim().length > 40 ||
        quantity < 1 ||
        quantity > 1000000 ||
        rateRupees < 0 ||
        rateRupees > 1000000000 ||
        lossChargeRupees < 0 ||
        lossChargeRupees > 1000000000 ||
        !['per_day', 'per_event'].contains(pricingMode) ||
        (oneOffImagePath?.length ?? 0) > 700000) {
      throw ArgumentError('Invalid booking item');
    }
    final lineId = id ?? const Uuid().v4();
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      final booking =
          await (database.select(database.localBookings)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.id.equals(bookingId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (booking == null || !['draft', 'confirmed'].contains(booking.status)) {
        throw StateError('Booking cannot be edited');
      }
      final old = await get(shopId, lineId);
      if (old != null &&
          (old.bookingId != bookingId || old.deletedAt != null)) {
        throw StateError('Booking item cannot be changed');
      }
      await database
          .into(database.localBookingItems)
          .insertOnConflictUpdate(
            LocalBookingItemsCompanion.insert(
              id: lineId,
              shopId: shopId,
              bookingId: bookingId,
              itemId: Value(itemId),
              oneOffName: Value(name),
              oneOffImagePath: Value(oneOffImagePath),
              unit: unit.trim(),
              quantity: quantity,
              rateRupees: rateRupees,
              lossChargeRupees: lossChargeRupees,
              pricingMode: pricingMode,
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
              deletedAt: const Value(null),
              serverVersion: Value(old?.serverVersion ?? 0),
            ),
          );
      await _queue(shopId, lineId, 'upsert');
    });
    return lineId;
  }

  Future<void> remove(
    String shopId,
    String id,
  ) => database.transaction(() async {
    final line = await get(shopId, id);
    if (line == null || line.deletedAt != null) return;
    final booking =
        await (database.select(database.localBookings)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(line.bookingId),
            ))
            .getSingleOrNull();
    if (booking == null || !['draft', 'confirmed'].contains(booking.status)) {
      throw StateError('Booking cannot be edited');
    }
    final now = DateTime.now().toUtc();
    await (database.update(
      database.localBookingItems,
    )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).write(
      LocalBookingItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await _queue(shopId, id, 'delete');
  });

  Future<void> _queue(String shopId, String id, String operation) async {
    await (database.delete(database.syncOutbox)..where(
          (t) =>
              t.shopId.equals(shopId) &
              t.entityType.equals('booking_item') &
              t.entityId.equals(id),
        ))
        .go();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            shopId: shopId,
            entityType: 'booking_item',
            entityId: id,
            operation: operation,
            queuedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<List<PendingBookingItem>> _pending(
    String shopId, {
    required bool conflicts,
  }) async {
    final blocked = conflicts
        ? <SyncOutboxData>[]
        : await (database.select(database.syncOutbox)..where(
                (t) => t.shopId.equals(shopId) & t.lastError.equals('conflict'),
              ))
              .get();
    final blockedBookings = blocked
        .where((row) => row.entityType == 'booking')
        .map((row) => row.entityId)
        .toSet();
    final blockedItems = blocked
        .where((row) => row.entityType == 'item')
        .map((row) => row.entityId)
        .toSet();
    final rows =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('booking_item') &
                    (conflicts
                        ? t.lastError.equals('conflict')
                        : t.lastError.isNull()),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
            .get();
    final result = <PendingBookingItem>[];
    for (final row in rows) {
      final line = await get(shopId, row.entityId);
      if (line != null &&
          !blockedBookings.contains(line.bookingId) &&
          !blockedItems.contains(line.itemId)) {
        result.add(PendingBookingItem(row, line));
        if (!conflicts && result.length == 50) break;
      }
    }
    return result;
  }

  Future<List<PendingBookingItem>> pending(String shopId) =>
      _pending(shopId, conflicts: false);
  Future<List<PendingBookingItem>> conflicts(String shopId) =>
      _pending(shopId, conflicts: true);
}
