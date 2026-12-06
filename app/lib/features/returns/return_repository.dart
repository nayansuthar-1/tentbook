import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../dispatch/dispatch_repository.dart';
import '../profile/profile_repository.dart';

final returnRepositoryProvider = Provider<ReturnRepository>(
  (ref) => ReturnRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(dispatchRepositoryProvider),
  ),
);

class ReturnCount {
  const ReturnCount(
    this.bookingItemId,
    this.returned,
    this.damaged,
    this.lost, {
    this.overrideRupees,
    this.waived = false,
  });
  final String bookingItemId;
  final int returned;
  final int damaged;
  final int lost;
  final int? overrideRupees;
  final bool waived;
}

class ReturnBalance {
  const ReturnBalance(
    this.bookingItemId,
    this.dispatched,
    this.returned,
    this.damaged,
    this.lost,
    this.lossChargeRupees,
  );
  final String bookingItemId;
  final int dispatched;
  final int returned;
  final int damaged;
  final int lost;
  final int lossChargeRupees;
  int get remaining => dispatched - returned - lost;
}

int returnCharge(ReturnCount count, int lossRate) => count.waived
    ? 0
    : count.overrideRupees ?? (count.damaged + count.lost) * lossRate;

class PendingReturn {
  const PendingReturn(this.row, this.record, this.lines);
  final SyncOutboxData row;
  final LocalReturnRecord record;
  final List<LocalReturnLine> lines;
}

class ReturnRepository {
  ReturnRepository(this.database, this.dispatches);
  final AppDatabase database;
  final DispatchRepository dispatches;

  Future<List<LocalReturnRecord>> records(String shopId, String bookingId) =>
      (database.select(database.localReturnRecords)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.bookingId.equals(bookingId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.returnedAt)]))
          .get();

  Future<List<LocalReturnLine>> lines(String shopId, String recordId) =>
      (database.select(database.localReturnLines)..where(
            (t) =>
                t.shopId.equals(shopId) &
                t.returnRecordId.equals(recordId) &
                t.deletedAt.isNull(),
          ))
          .get();

  Future<List<ReturnBalance>> balances(String shopId, String bookingId) async {
    final dispatch = await dispatches.forBooking(shopId, bookingId);
    if (dispatch == null) return [];
    final sent = await dispatches.lines(shopId, dispatch.id);
    final booked =
        await (database.select(database.localBookingItems)..where(
              (t) => t.shopId.equals(shopId) & t.bookingId.equals(bookingId),
            ))
            .get();
    final rates = {for (final line in booked) line.id: line.lossChargeRupees};
    final allRecords = await records(shopId, bookingId);
    final totals = <String, (int, int, int)>{};
    for (final record in allRecords) {
      for (final line in await lines(shopId, record.id)) {
        final prior = totals[line.bookingItemId] ?? (0, 0, 0);
        totals[line.bookingItemId] = (
          prior.$1 + line.returnedQuantity,
          prior.$2 + line.damagedQuantity,
          prior.$3 + line.lostQuantity,
        );
      }
    }
    return [
      for (final line in sent)
        ReturnBalance(
          line.bookingItemId,
          line.quantity,
          (totals[line.bookingItemId] ?? (0, 0, 0)).$1,
          (totals[line.bookingItemId] ?? (0, 0, 0)).$2,
          (totals[line.bookingItemId] ?? (0, 0, 0)).$3,
          rates[line.bookingItemId] ?? 0,
        ),
    ];
  }

  Future<String> add(
    String shopId,
    String bookingId, {
    required List<ReturnCount> counts,
    String? notes,
    required bool canWrite,
  }) async {
    if (!canWrite) throw StateError('Write permission required');
    final trimmedNotes = notes?.trim();
    if (counts.isEmpty ||
        counts.length > 500 ||
        counts.map((c) => c.bookingItemId).toSet().length != counts.length ||
        (trimmedNotes?.length ?? 0) > 2000 ||
        counts.any(
          (c) =>
              c.returned < 0 ||
              c.damaged < 0 ||
              c.lost < 0 ||
              c.damaged > c.returned ||
              c.returned + c.lost < 1 ||
              (c.overrideRupees != null && c.overrideRupees! < 0) ||
              (c.waived && c.overrideRupees != null),
        ) ||
        (counts.any((c) => c.waived || c.overrideRupees != null) &&
            (trimmedNotes == null || trimmedNotes.isEmpty))) {
      throw ArgumentError('Invalid return');
    }
    final now = DateTime.now().toUtc();
    final id = const Uuid().v4();
    await database.transaction(() async {
      final shop =
          await (database.select(database.localShops)
                ..where((t) => t.id.equals(shopId) & t.deletedAt.isNull()))
              .getSingleOrNull();
      final booking =
          await (database.select(database.localBookings)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.id.equals(bookingId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (shop == null ||
          shop.ownerName.trim().isEmpty ||
          !['dispatched', 'returned'].contains(booking?.status)) {
        throw StateError('Booking cannot be returned');
      }
      final balance = await balances(shopId, bookingId);
      final byId = {for (final row in balance) row.bookingItemId: row};
      if (balance.isEmpty ||
          balance.every((row) => row.remaining == 0) ||
          counts.any(
            (c) =>
                !byId.containsKey(c.bookingItemId) ||
                c.returned + c.lost > byId[c.bookingItemId]!.remaining,
          )) {
        throw StateError('Return exceeds dispatched count');
      }
      await database
          .into(database.localReturnRecords)
          .insert(
            LocalReturnRecordsCompanion.insert(
              id: id,
              shopId: shopId,
              bookingId: bookingId,
              staffId: '',
              staffName: Value(shop.ownerName.trim()),
              returnedAt: now,
              notes: Value(trimmedNotes?.isEmpty == true ? null : trimmedNotes),
              createdAt: now,
              updatedAt: now,
            ),
          );
      for (final count in counts) {
        await database
            .into(database.localReturnLines)
            .insert(
              LocalReturnLinesCompanion.insert(
                id: const Uuid().v4(),
                shopId: shopId,
                bookingId: bookingId,
                returnRecordId: id,
                bookingItemId: count.bookingItemId,
                returnedQuantity: count.returned,
                damagedQuantity: count.damaged,
                lostQuantity: count.lost,
                chargeOverrideRupees: Value(count.overrideRupees),
                chargeWaived: Value(count.waived),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      final after = await balances(shopId, bookingId);
      if (after.every((row) => row.remaining == 0)) {
        await (database.update(database.localBookings)
              ..where((t) => t.shopId.equals(shopId) & t.id.equals(bookingId)))
            .write(
              LocalBookingsCompanion(
                status: const Value('returned'),
                updatedAt: Value(now),
              ),
            );
      }
      await database
          .into(database.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              shopId: shopId,
              entityType: 'return',
              entityId: id,
              operation: 'upsert',
              queuedAt: now,
            ),
          );
    });
    return id;
  }

  Future<List<PendingReturn>> _pending(String shopId, bool conflicts) async {
    final outbox =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('return') &
                    (conflicts
                        ? t.lastError.equals('conflict')
                        : t.lastError.isNull()),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
            .get();
    final blocked =
        await (database.select(database.syncOutbox)..where(
              (t) => t.shopId.equals(shopId) & t.lastError.equals('conflict'),
            ))
            .get();
    final blockedIds = blocked.map((row) => row.entityId).toSet();
    final blockedBookings = <String>{};
    for (final row in blocked.where((row) => row.entityType == 'return')) {
      final record =
          await (database.select(database.localReturnRecords)..where(
                (t) => t.shopId.equals(shopId) & t.id.equals(row.entityId),
              ))
              .getSingleOrNull();
      if (record != null) blockedBookings.add(record.bookingId);
    }
    final result = <PendingReturn>[];
    for (final entry in outbox) {
      final record =
          await (database.select(database.localReturnRecords)..where(
                (t) => t.shopId.equals(shopId) & t.id.equals(entry.entityId),
              ))
              .getSingleOrNull();
      if (record == null) continue;
      final counted = await lines(shopId, record.id);
      if (!conflicts &&
          (blockedIds.contains(record.bookingId) ||
              blockedIds.contains(
                (await dispatches.forBooking(shopId, record.bookingId))?.id,
              ) ||
              counted.any((line) => blockedIds.contains(line.bookingItemId)) ||
              blockedBookings.contains(record.bookingId))) {
        continue;
      }
      result.add(PendingReturn(entry, record, counted));
      if (!conflicts && result.length == 20) break;
    }
    return result;
  }

  Future<List<PendingReturn>> pending(String shopId) => _pending(shopId, false);
  Future<List<PendingReturn>> conflicts(String shopId) =>
      _pending(shopId, true);
}
