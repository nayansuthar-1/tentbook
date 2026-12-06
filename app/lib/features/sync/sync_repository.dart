import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/business_profile.dart';
import '../profile/profile_repository.dart';

class PendingCustomer {
  const PendingCustomer(this.row, this.customer);
  final SyncOutboxData row;
  final LocalCustomer customer;
}

class PendingLogo {
  const PendingLogo(this.row, this.logoData);
  final SyncOutboxData row;
  final String? logoData;
}

class SyncCounts {
  const SyncCounts({
    required this.pending,
    required this.conflicts,
    this.lastSuccess,
  });
  final int pending;
  final int conflicts;
  final DateTime? lastSuccess;
}

final syncRepositoryProvider = Provider<SyncRepository>(
  (ref) => SyncRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(profileRepositoryProvider),
  ),
);

class SyncRepository {
  SyncRepository(this.database, this.profiles);
  final AppDatabase database;
  final ProfileRepository profiles;

  Future<PendingLogo?> pendingLogo(String shopId) async {
    final row =
        await (database.select(database.syncOutbox)..where(
              (t) => t.shopId.equals(shopId) & t.entityType.equals('shop_logo'),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return PendingLogo(row, (await profiles.load(shopId))?.logoPath);
  }

  Future<LocalCustomer?> customer(String shopId, String id) => (database.select(
    database.localCustomers,
  )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).getSingleOrNull();

  Future<String> saveCustomer(
    String shopId, {
    String? id,
    required String name,
    String? phone,
    String? address,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 160 ||
        (phone?.trim().length ?? 0) > 20 ||
        (address?.trim().length ?? 0) > 500) {
      throw ArgumentError('Invalid customer details');
    }
    final customerId = id ?? const Uuid().v4();
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      final old = await customer(shopId, customerId);
      await database
          .into(database.localCustomers)
          .insertOnConflictUpdate(
            LocalCustomersCompanion.insert(
              id: customerId,
              shopId: shopId,
              name: name.trim(),
              phone: Value(phone?.trim()),
              address: Value(address?.trim()),
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
              deletedAt: const Value(null),
              serverVersion: Value(old?.serverVersion ?? 0),
            ),
          );
      await _queue(shopId, customerId, 'upsert');
    });
    return customerId;
  }

  Future<void> deleteCustomer(String shopId, String id) =>
      database.transaction(() async {
        final old = await customer(shopId, id);
        if (old == null) return;
        final now = DateTime.now().toUtc();
        await (database.update(
          database.localCustomers,
        )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).write(
          LocalCustomersCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
        await _queue(shopId, id, 'delete');
      });

  Future<void> _queue(String shopId, String id, String operation) async {
    await (database.delete(database.syncOutbox)..where(
          (t) =>
              t.shopId.equals(shopId) &
              t.entityType.equals('customer') &
              t.entityId.equals(id),
        ))
        .go();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            shopId: shopId,
            entityType: 'customer',
            entityId: id,
            operation: operation,
            queuedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<List<PendingCustomer>> pendingCustomers(
    String shopId, {
    int limit = 50,
  }) async {
    final rows =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('customer') &
                    t.lastError.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)])
              ..limit(limit))
            .get();
    final pending = <PendingCustomer>[];
    for (final row in rows) {
      final local = await customer(shopId, row.entityId);
      if (local != null) pending.add(PendingCustomer(row, local));
    }
    return pending;
  }

  Future<List<PendingCustomer>> conflicts(String shopId) async {
    final rows =
        await (database.select(database.syncOutbox)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.entityType.equals('customer') &
                  t.lastError.equals('conflict'),
            ))
            .get();
    final result = <PendingCustomer>[];
    for (final row in rows) {
      final local = await customer(shopId, row.entityId);
      if (local != null) result.add(PendingCustomer(row, local));
    }
    return result;
  }

  Future<int> cursor(String shopId) async =>
      (await (database.select(
        database.syncStates,
      )..where((t) => t.shopId.equals(shopId))).getSingleOrNull())?.cursor ??
      0;

  Future<void> markApplied(
    String shopId,
    int sequence, {
    String? customerId,
    String? itemId,
    String? bookingId,
    String? bookingItemId,
    String? dispatchId,
    String? returnId,
    String? financeBookingId,
    String? paymentId,
    String? invoiceId,
    int? version,
  }) => database.transaction(() async {
    await (database.delete(database.syncOutbox)
          ..where((t) => t.shopId.equals(shopId) & t.sequence.equals(sequence)))
        .go();
    if (customerId != null && version != null) {
      final newer =
          await (database.select(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('customer') &
                    t.entityId.equals(customerId),
              ))
              .getSingleOrNull();
      if (newer != null) {
        await (database.update(database.localCustomers)
              ..where((t) => t.shopId.equals(shopId) & t.id.equals(customerId)))
            .write(LocalCustomersCompanion(serverVersion: Value(version)));
      }
    }
    if (itemId != null && version != null) {
      final newer =
          await (database.select(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('item') &
                    t.entityId.equals(itemId),
              ))
              .getSingleOrNull();
      if (newer != null) {
        await (database.update(database.localItems)
              ..where((t) => t.shopId.equals(shopId) & t.id.equals(itemId)))
            .write(LocalItemsCompanion(serverVersion: Value(version)));
      }
    }
    if (bookingId != null && version != null) {
      final newer =
          await (database.select(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('booking') &
                    t.entityId.equals(bookingId),
              ))
              .getSingleOrNull();
      if (newer != null) {
        await (database.update(database.localBookings)
              ..where((t) => t.shopId.equals(shopId) & t.id.equals(bookingId)))
            .write(LocalBookingsCompanion(serverVersion: Value(version)));
      }
    }
    if (bookingItemId != null && version != null) {
      final newer =
          await (database.select(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('booking_item') &
                    t.entityId.equals(bookingItemId),
              ))
              .getSingleOrNull();
      if (newer != null) {
        await (database.update(database.localBookingItems)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(bookingItemId),
            ))
            .write(LocalBookingItemsCompanion(serverVersion: Value(version)));
      }
    }
    if (dispatchId != null && version != null) {
      await (database.update(database.localDispatchRecords)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(dispatchId)))
          .write(LocalDispatchRecordsCompanion(serverVersion: Value(version)));
    }
    if (returnId != null && version != null) {
      await (database.update(database.localReturnRecords)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(returnId)))
          .write(LocalReturnRecordsCompanion(serverVersion: Value(version)));
    }
    if (financeBookingId != null && version != null) {
      await (database.update(database.localBookings)..where(
            (t) => t.shopId.equals(shopId) & t.id.equals(financeBookingId),
          ))
          .write(LocalBookingsCompanion(serverVersion: Value(version)));
    }
    if (paymentId != null && version != null) {
      await (database.update(database.localPayments)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(paymentId)))
          .write(LocalPaymentsCompanion(serverVersion: Value(version)));
    }
    if (invoiceId != null && version != null) {
      await (database.update(database.localInvoices)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(invoiceId)))
          .write(LocalInvoicesCompanion(serverVersion: Value(version)));
    }
  });

  Future<void> markConflict(
    String shopId,
    int sequence,
    String id,
    int version, {
    String entityType = 'customer',
  }) => database.transaction(() async {
    if (entityType == 'item') {
      await (database.update(database.localItems)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalItemsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'booking') {
      await (database.update(database.localBookings)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalBookingsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'booking_item') {
      await (database.update(database.localBookingItems)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalBookingItemsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'dispatch') {
      await (database.update(database.localDispatchRecords)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalDispatchRecordsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'return') {
      await (database.update(database.localReturnRecords)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalReturnRecordsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'payment') {
      await (database.update(database.localPayments)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalPaymentsCompanion(serverVersion: Value(version)));
    } else if (entityType == 'invoice') {
      await (database.update(database.localInvoices)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalInvoicesCompanion(serverVersion: Value(version)));
    } else if (entityType == 'booking_finance') {
      await (database.update(database.localBookings)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalBookingsCompanion(serverVersion: Value(version)));
    } else {
      await (database.update(database.localCustomers)
            ..where((t) => t.shopId.equals(shopId) & t.id.equals(id)))
          .write(LocalCustomersCompanion(serverVersion: Value(version)));
    }
    final row =
        await (database.select(database.syncOutbox)..where(
              (t) => t.shopId.equals(shopId) & t.sequence.equals(sequence),
            ))
            .getSingleOrNull();
    if (row != null) {
      await (database.update(
        database.syncOutbox,
      )..where((t) => t.sequence.equals(sequence))).write(
        SyncOutboxCompanion(
          lastError: const Value('conflict'),
          attempts: Value(row.attempts + 1),
        ),
      );
    }
  });

  Future<void> markFailure(String shopId, int sequence) async {
    final row =
        await (database.select(database.syncOutbox)..where(
              (t) => t.shopId.equals(shopId) & t.sequence.equals(sequence),
            ))
            .getSingleOrNull();
    if (row != null) {
      await (database.update(
        database.syncOutbox,
      )..where((t) => t.sequence.equals(sequence))).write(
        SyncOutboxCompanion(
          attempts: Value(row.attempts + 1),
          lastError: const Value(null),
        ),
      );
    }
  }

  Future<void> keepLocal(String shopId, int sequence) =>
      (database.update(database.syncOutbox)..where(
            (t) =>
                t.shopId.equals(shopId) &
                t.sequence.equals(sequence) &
                t.lastError.equals('conflict'),
          ))
          .write(const SyncOutboxCompanion(lastError: Value(null)));

  Future<void> useServer(String shopId, int sequence) => database.transaction(
    () async {
      final pending =
          await (database.select(database.syncOutbox)..where(
                (t) => t.shopId.equals(shopId) & t.sequence.equals(sequence),
              ))
              .getSingleOrNull();
      if (pending?.entityType == 'dispatch') {
        await (database.delete(database.localDispatchLines)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.dispatchRecordId.equals(pending!.entityId),
            ))
            .go();
        await (database.delete(database.localDispatchRecords)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(pending!.entityId),
            ))
            .go();
      }
      if (pending?.entityType == 'return') {
        await (database.delete(database.localReturnLines)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.returnRecordId.equals(pending!.entityId),
            ))
            .go();
        await (database.delete(database.localReturnRecords)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(pending!.entityId),
            ))
            .go();
      }
      if (pending?.entityType == 'payment') {
        await (database.delete(database.localPayments)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(pending!.entityId),
            ))
            .go();
      }
      if (pending?.entityType == 'invoice') {
        await (database.delete(database.localInvoices)..where(
              (t) => t.shopId.equals(shopId) & t.id.equals(pending!.entityId),
            ))
            .go();
      }
      await markApplied(shopId, sequence);
      await database
          .into(database.syncStates)
          .insertOnConflictUpdate(
            SyncStatesCompanion.insert(shopId: shopId, cursor: const Value(0)),
          );
    },
  );

  Future<void> applyPage(
    String shopId,
    List<Map<String, dynamic>> changes,
    int nextCursor, {
    required bool finished,
  }) => database.transaction(() async {
    for (final change in changes) {
      final type = change['entityType'] as String;
      final id = change['id'] as String;
      final version = change['version'] as int;
      final data = change['data'] as Map<String, dynamic>;
      final pending =
          await (database.select(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals(type) &
                    t.entityId.equals(id),
              ))
              .getSingleOrNull();
      if (pending != null) continue;
      if (type == 'shop') {
        if (id != shopId) continue;
        await profiles.seedFromServer(BusinessProfile.fromServer(data));
        await (database.update(database.localShops)
              ..where((t) => t.id.equals(shopId)))
            .write(LocalShopsCompanion(serverVersion: Value(version)));
      } else if (type == 'customer') {
        await database
            .into(database.localCustomers)
            .insertOnConflictUpdate(
              LocalCustomersCompanion.insert(
                id: id,
                shopId: shopId,
                name: data['name'] as String,
                phone: Value(data['phone'] as String?),
                address: Value(data['address'] as String?),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      } else if (type == 'item') {
        await database
            .into(database.localItems)
            .insertOnConflictUpdate(
              LocalItemsCompanion.insert(
                id: id,
                shopId: shopId,
                masterItemId: Value(data['masterItemId'] as String?),
                name: data['name'] as String,
                unit: data['unit'] as String,
                stockQuantity: data['stockQuantity'] as int,
                pricingMode: data['pricingMode'] as String,
                rateRupees: data['rateRupees'] as int,
                lossChargeRupees: data['lossChargeRupees'] as int,
                imagePath: Value(data['imagePath'] as String?),
                isActive: Value(data['isActive'] as bool),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      } else if (type == 'booking') {
        await database
            .into(database.localBookings)
            .insertOnConflictUpdate(
              LocalBookingsCompanion.insert(
                id: id,
                shopId: shopId,
                customerId: data['customerId'] as String,
                venue: Value(data['venue'] as String?),
                eventType: data['eventType'] as String,
                eventStartDate: data['eventStartDate'] as String,
                eventEndDate: data['eventEndDate'] as String,
                deliveryAt: Value(
                  data['deliveryAt'] == null
                      ? null
                      : DateTime.parse(data['deliveryAt'] as String),
                ),
                expectedReturnAt: Value(
                  data['expectedReturnAt'] == null
                      ? null
                      : DateTime.parse(data['expectedReturnAt'] as String),
                ),
                status: data['status'] as String,
                cancellationReason: Value(
                  data['cancellationReason'] as String?,
                ),
                notes: Value(data['notes'] as String?),
                extraChargesRupees: Value(
                  (data['extraChargesRupees'] as num).toInt(),
                ),
                discountRupees: Value((data['discountRupees'] as num).toInt()),
                gstEnabled: Value(data['gstEnabled'] as bool),
                gstBasisPoints: Value(data['gstBasisPoints'] as int),
                dueDate: Value(data['dueDate'] as String?),
                createdByStaffId: Value(data['createdByStaffId'] as String?),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      } else if (type == 'booking_item') {
        await database
            .into(database.localBookingItems)
            .insertOnConflictUpdate(
              LocalBookingItemsCompanion.insert(
                id: id,
                shopId: shopId,
                bookingId: data['bookingId'] as String,
                itemId: Value(data['itemId'] as String?),
                oneOffName: Value(data['oneOffName'] as String?),
                oneOffImagePath: Value(data['oneOffImagePath'] as String?),
                unit: data['unit'] as String,
                quantity: data['quantity'] as int,
                rateRupees: (data['rateRupees'] as num).toInt(),
                lossChargeRupees: (data['lossChargeRupees'] as num).toInt(),
                pricingMode: data['pricingMode'] as String,
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      } else if (type == 'dispatch') {
        await database
            .into(database.localDispatchRecords)
            .insertOnConflictUpdate(
              LocalDispatchRecordsCompanion.insert(
                id: id,
                shopId: shopId,
                bookingId: data['bookingId'] as String,
                staffId: data['staffId'] as String? ?? '',
                staffName: Value(data['staffName'] as String),
                customerRepresentative: Value(
                  data['customerRepresentative'] as String?,
                ),
                proofImagePath: Value(data['proofImagePath'] as String?),
                dispatchedAt: DateTime.parse(data['dispatchedAt'] as String),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
        for (final raw in data['lines'] as List) {
          final line = raw as Map<String, dynamic>;
          await database
              .into(database.localDispatchLines)
              .insertOnConflictUpdate(
                LocalDispatchLinesCompanion.insert(
                  id: line['id'] as String,
                  shopId: shopId,
                  bookingId: data['bookingId'] as String,
                  dispatchRecordId: id,
                  bookingItemId: line['bookingItemId'] as String,
                  quantity: line['quantity'] as int,
                  createdAt: DateTime.parse(line['createdAt'] as String),
                  updatedAt: DateTime.parse(line['updatedAt'] as String),
                  deletedAt: Value(
                    line['deletedAt'] == null
                        ? null
                        : DateTime.parse(line['deletedAt'] as String),
                  ),
                ),
              );
        }
      } else if (type == 'return') {
        await database
            .into(database.localReturnRecords)
            .insertOnConflictUpdate(
              LocalReturnRecordsCompanion.insert(
                id: id,
                shopId: shopId,
                bookingId: data['bookingId'] as String,
                staffId: data['staffId'] as String? ?? '',
                staffName: Value(data['staffName'] as String),
                returnedAt: DateTime.parse(data['returnedAt'] as String),
                notes: Value(data['notes'] as String?),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
        for (final raw in data['lines'] as List) {
          final line = raw as Map<String, dynamic>;
          await database
              .into(database.localReturnLines)
              .insertOnConflictUpdate(
                LocalReturnLinesCompanion.insert(
                  id: line['id'] as String,
                  shopId: shopId,
                  bookingId: data['bookingId'] as String,
                  returnRecordId: id,
                  bookingItemId: line['bookingItemId'] as String,
                  returnedQuantity: line['returnedQuantity'] as int,
                  damagedQuantity: line['damagedQuantity'] as int,
                  lostQuantity: line['lostQuantity'] as int,
                  chargeOverrideRupees: Value(
                    (line['chargeOverrideRupees'] as num?)?.toInt(),
                  ),
                  chargeWaived: Value(line['chargeWaived'] as bool),
                  createdAt: DateTime.parse(line['createdAt'] as String),
                  updatedAt: DateTime.parse(line['updatedAt'] as String),
                  deletedAt: Value(
                    line['deletedAt'] == null
                        ? null
                        : DateTime.parse(line['deletedAt'] as String),
                  ),
                ),
              );
        }
      } else if (type == 'payment') {
        await database
            .into(database.localPayments)
            .insertOnConflictUpdate(
              LocalPaymentsCompanion.insert(
                id: id,
                shopId: shopId,
                bookingId: data['bookingId'] as String,
                kind: data['kind'] as String,
                amountRupees: (data['amountRupees'] as num).toInt(),
                mode: data['mode'] as String,
                paidAt: DateTime.parse(data['paidAt'] as String),
                note: Value(data['note'] as String?),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      } else if (type == 'invoice') {
        await database
            .into(database.localInvoices)
            .insertOnConflictUpdate(
              LocalInvoicesCompanion.insert(
                id: id,
                shopId: shopId,
                bookingId: data['bookingId'] as String,
                invoiceNumber: data['invoiceNumber'] as String,
                issuedAt: DateTime.parse(data['issuedAt'] as String),
                snapshotJson: jsonEncode(data['snapshot']),
                grandTotalRupees: (data['grandTotalRupees'] as num).toInt(),
                paidRupees: (data['paidRupees'] as num).toInt(),
                dueRupees: (data['dueRupees'] as num).toInt(),
                createdAt: DateTime.parse(data['createdAt'] as String),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  data['deletedAt'] == null
                      ? null
                      : DateTime.parse(data['deletedAt'] as String),
                ),
                serverVersion: Value(version),
              ),
            );
      }
    }
    await database
        .into(database.syncStates)
        .insertOnConflictUpdate(
          SyncStatesCompanion.insert(
            shopId: shopId,
            cursor: Value(nextCursor),
            lastSuccessAt: Value(finished ? DateTime.now().toUtc() : null),
          ),
        );
  });

  Future<SyncCounts> counts(String shopId) async {
    final rows = await (database.select(
      database.syncOutbox,
    )..where((t) => t.shopId.equals(shopId))).get();
    final state = await (database.select(
      database.syncStates,
    )..where((t) => t.shopId.equals(shopId))).getSingleOrNull();
    return SyncCounts(
      pending: rows.length,
      conflicts: rows.where((row) => row.lastError == 'conflict').length,
      lastSuccess: state?.lastSuccessAt,
    );
  }
}
