import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

final dispatchRepositoryProvider = Provider<DispatchRepository>(
  (ref) => DispatchRepository(ref.watch(appDatabaseProvider)),
);

class DispatchCount {
  const DispatchCount(this.bookingItemId, this.quantity);
  final String bookingItemId;
  final int quantity;
}

class PendingDispatch {
  const PendingDispatch(this.row, this.record, this.lines);
  final SyncOutboxData row;
  final LocalDispatchRecord record;
  final List<LocalDispatchLine> lines;
}

class DispatchRepository {
  DispatchRepository(this.database);
  final AppDatabase database;

  Future<LocalDispatchRecord?> forBooking(String shopId, String bookingId) async {
    final rows = await (database.select(database.localDispatchRecords)..where(
            (t) =>
                t.shopId.equals(shopId) &
                t.bookingId.equals(bookingId) &
                t.deletedAt.isNull(),
          ))
          .get();
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<LocalDispatchLine>> lines(String shopId, String recordId) =>
      (database.select(database.localDispatchLines)..where(
            (t) =>
                t.shopId.equals(shopId) &
                t.dispatchRecordId.equals(recordId) &
                t.deletedAt.isNull(),
          ))
          .get();

  Future<String> dispatch(
    String shopId,
    String bookingId, {
    required String representative,
    required List<DispatchCount> counts,
    String? proofImagePath,
    required bool canWrite,
  }) async {
    if (!canWrite) throw StateError('Write permission required');
    final recipient = representative.trim();
    if (recipient.isEmpty ||
        recipient.length > 160 ||
        (proofImagePath?.length ?? 0) > 700000 ||
        (proofImagePath != null &&
            !RegExp(
              r'^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$',
            ).hasMatch(proofImagePath)) ||
        counts.isEmpty ||
        counts.length > 500 ||
        counts.map((line) => line.bookingItemId).toSet().length !=
            counts.length ||
        counts.any((line) => line.quantity < 1)) {
      throw ArgumentError('Invalid dispatch');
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
          booking?.status != 'confirmed' ||
          await forBooking(shopId, bookingId) != null) {
        throw StateError('Booking cannot be dispatched');
      }
      final bookingLines =
          await (database.select(database.localBookingItems)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.bookingId.equals(bookingId) &
                    t.deletedAt.isNull(),
              ))
              .get();
      final quantities = {
        for (final line in bookingLines) line.id: line.quantity,
      };
      if (counts.any(
        (line) =>
            !quantities.containsKey(line.bookingItemId) ||
            line.quantity > quantities[line.bookingItemId]!,
      )) {
        throw StateError('Dispatch count exceeds booking');
      }
      await database
          .into(database.localDispatchRecords)
          .insert(
            LocalDispatchRecordsCompanion.insert(
              id: id,
              shopId: shopId,
              bookingId: bookingId,
              staffId: '',
              staffName: Value(shop.ownerName.trim()),
              customerRepresentative: Value(recipient),
              proofImagePath: Value(proofImagePath),
              dispatchedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      for (final line in counts) {
        await database
            .into(database.localDispatchLines)
            .insert(
              LocalDispatchLinesCompanion.insert(
                id: const Uuid().v4(),
                shopId: shopId,
                bookingId: bookingId,
                dispatchRecordId: id,
                bookingItemId: line.bookingItemId,
                quantity: line.quantity,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      await (database.update(
        database.localBookings,
      )..where((t) => t.shopId.equals(shopId) & t.id.equals(bookingId))).write(
        LocalBookingsCompanion(
          status: const Value('dispatched'),
          updatedAt: Value(now),
        ),
      );
      await database
          .into(database.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              shopId: shopId,
              entityType: 'dispatch',
              entityId: id,
              operation: 'upsert',
              queuedAt: now,
            ),
          );
    });
    return id;
  }

  Future<List<PendingDispatch>> _pending(String shopId, bool conflicts) async {
    final outbox =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('dispatch') &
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
    final result = <PendingDispatch>[];
    for (final entry in outbox) {
      final record =
          await (database.select(database.localDispatchRecords)..where(
                (t) => t.shopId.equals(shopId) & t.id.equals(entry.entityId),
              ))
              .getSingleOrNull();
      if (record == null) continue;
      final counted = await lines(shopId, record.id);
      if (!conflicts &&
          (blockedIds.contains(record.bookingId) ||
              counted.any((line) => blockedIds.contains(line.bookingItemId)))) {
        continue;
      }
      result.add(PendingDispatch(entry, record, counted));
      if (!conflicts && result.length == 20) break;
    }
    return result;
  }

  Future<List<PendingDispatch>> pending(String shopId) =>
      _pending(shopId, false);
  Future<List<PendingDispatch>> conflicts(String shopId) =>
      _pending(shopId, true);
}
