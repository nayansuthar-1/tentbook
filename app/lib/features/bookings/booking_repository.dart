import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => BookingRepository(ref.watch(appDatabaseProvider)),
);

class BookingDraft {
  const BookingDraft({
    required this.customerId,
    required this.eventType,
    required this.startDate,
    required this.endDate,
    this.venue,
    this.deliveryAt,
    this.expectedReturnAt,
    this.notes,
    this.status = 'draft',
    this.cancellationReason,
  });

  final String customerId;
  final String eventType;
  final String startDate;
  final String endDate;
  final String? venue;
  final DateTime? deliveryAt;
  final DateTime? expectedReturnAt;
  final String? notes;
  final String status;
  final String? cancellationReason;
}

class PendingBooking {
  const PendingBooking(this.row, this.booking);
  final SyncOutboxData row;
  final LocalBooking booking;
}

class BookingRepository {
  BookingRepository(this.database);
  final AppDatabase database;

  Stream<List<LocalBooking>> watchBookings(String shopId) =>
      (database.select(database.localBookings)
            ..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.eventStartDate)]))
          .watch();

  Stream<List<LocalCustomer>> watchCustomers(String shopId) =>
      (database.select(database.localCustomers)
            ..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.name)]))
          .watch();

  Future<LocalBooking?> get(String shopId, String id) => (database.select(
    database.localBookings,
  )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).getSingleOrNull();

  static bool _validDate(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final parsed = DateTime.tryParse(value);
    return parsed != null &&
        '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}' ==
            value;
  }

  Future<String> save(String shopId, BookingDraft draft, {String? id}) async {
    final bookingId = id ?? const Uuid().v4();
    final venue = draft.venue?.trim();
    final notes = draft.notes?.trim();
    final reason = draft.cancellationReason?.trim();
    if (!['wedding', 'mundan', 'feast', 'other'].contains(draft.eventType) ||
        !_validDate(draft.startDate) ||
        !_validDate(draft.endDate) ||
        draft.endDate.compareTo(draft.startDate) < 0 ||
        (venue?.length ?? 0) > 500 ||
        (notes?.length ?? 0) > 2000 ||
        (reason?.length ?? 0) > 500 ||
        (draft.status == 'cancelled') !=
            (reason != null && reason.isNotEmpty) ||
        (draft.deliveryAt != null &&
            draft.expectedReturnAt != null &&
            draft.expectedReturnAt!.isBefore(draft.deliveryAt!))) {
      throw ArgumentError('Invalid booking details');
    }
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      final customer =
          await (database.select(database.localCustomers)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.id.equals(draft.customerId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (customer == null) throw ArgumentError('Customer is required');
      final old = await get(shopId, bookingId);
      if (old?.deletedAt != null) throw StateError('Booking was deleted');
      if (old == null && draft.status != 'draft') {
        throw StateError('New bookings start as drafts');
      }
      if (old != null) {
        if ([
              'dispatched',
              'returned',
              'closed',
              'cancelled',
            ].contains(old.status) ||
            !(draft.status == old.status ||
                old.status == 'draft' &&
                    ['confirmed', 'cancelled'].contains(draft.status) ||
                old.status == 'confirmed' && draft.status == 'cancelled')) {
          throw StateError('Booking status cannot change this way');
        }
      }
      await database
          .into(database.localBookings)
          .insertOnConflictUpdate(
            LocalBookingsCompanion.insert(
              id: bookingId,
              shopId: shopId,
              customerId: draft.customerId,
              eventType: draft.eventType,
              eventStartDate: draft.startDate,
              eventEndDate: draft.endDate,
              venue: Value(venue?.isEmpty == true ? null : venue),
              deliveryAt: Value(draft.deliveryAt?.toUtc()),
              expectedReturnAt: Value(draft.expectedReturnAt?.toUtc()),
              notes: Value(notes?.isEmpty == true ? null : notes),
              status: draft.status,
              cancellationReason: Value(
                reason?.isEmpty == true ? null : reason,
              ),
              serverVersion: Value(old?.serverVersion ?? 0),
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
              deletedAt: const Value(null),
              extraChargesRupees: Value(old?.extraChargesRupees ?? 0),
              discountRupees: Value(old?.discountRupees ?? 0),
              gstEnabled: Value(old?.gstEnabled ?? false),
              gstBasisPoints: Value(old?.gstBasisPoints ?? 0),
              dueDate: Value(old?.dueDate),
              createdByStaffId: Value(old?.createdByStaffId),
            ),
          );
      await _queue(shopId, bookingId, 'upsert');
    });
    return bookingId;
  }

  Future<void> softDelete(String shopId, String id) =>
      database.transaction(() async {
        final old = await get(shopId, id);
        if (old == null || old.deletedAt != null) return;
        if (['dispatched', 'returned', 'closed'].contains(old.status)) {
          throw StateError('This booking cannot be deleted');
        }
        final now = DateTime.now().toUtc();
        await (database.update(
          database.localBookings,
        )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).write(
          LocalBookingsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
        await _queue(shopId, id, 'delete');
        final lines =
            await (database.select(database.localBookingItems)..where(
                  (t) =>
                      t.shopId.equals(shopId) &
                      t.bookingId.equals(id) &
                      t.deletedAt.isNull(),
                ))
                .get();
        for (final line in lines) {
          await (database.update(database.localBookingItems)
                ..where((t) => t.shopId.equals(shopId) & t.id.equals(line.id)))
              .write(
                LocalBookingItemsCompanion(
                  deletedAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
          await (database.delete(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('booking_item') &
                    t.entityId.equals(line.id),
              ))
              .go();
          await database
              .into(database.syncOutbox)
              .insert(
                SyncOutboxCompanion.insert(
                  shopId: shopId,
                  entityType: 'booking_item',
                  entityId: line.id,
                  operation: 'delete',
                  queuedAt: now,
                ),
              );
        }
      });

  Future<void> _queue(String shopId, String id, String operation) async {
    await (database.delete(database.syncOutbox)..where(
          (t) =>
              t.shopId.equals(shopId) &
              t.entityType.equals('booking') &
              t.entityId.equals(id),
        ))
        .go();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            shopId: shopId,
            entityType: 'booking',
            entityId: id,
            operation: operation,
            queuedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<List<PendingBooking>> _pending(
    String shopId, {
    required bool conflicts,
  }) async {
    final blockedCustomers = conflicts
        ? <String>{}
        : (await (database.select(database.syncOutbox)..where(
                    (t) =>
                        t.shopId.equals(shopId) &
                        t.entityType.equals('customer') &
                        t.lastError.equals('conflict'),
                  ))
                  .get())
              .map((row) => row.entityId)
              .toSet();
    final rows =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('booking') &
                    (conflicts
                        ? t.lastError.equals('conflict')
                        : t.lastError.isNull()),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
            .get();
    final result = <PendingBooking>[];
    for (final row in rows) {
      final booking = await get(shopId, row.entityId);
      if (booking != null && !blockedCustomers.contains(booking.customerId)) {
        result.add(PendingBooking(row, booking));
        if (!conflicts && result.length == 50) break;
      }
    }
    return result;
  }

  Future<List<PendingBooking>> pending(String shopId) =>
      _pending(shopId, conflicts: false);
  Future<List<PendingBooking>> conflicts(String shopId) =>
      _pending(shopId, conflicts: true);
}
