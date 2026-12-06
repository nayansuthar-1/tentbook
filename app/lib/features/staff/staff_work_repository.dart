import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../onboarding/license_controller.dart';
import '../profile/profile_repository.dart';
import 'staff_session.dart';

final staffWorkProvider = Provider<StaffWorkRepository>(
  (ref) => StaffWorkRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(staffGatewayProvider),
  ),
);

class StaffWorkRepository {
  StaffWorkRepository(this.database, this.gateway);
  final AppDatabase database;
  final StaffGateway gateway;

  Stream<List<LocalStaffTask>> watch(String shopId, String staffId) =>
      (database.select(database.localStaffTasks)
            ..where((t) => t.shopId.equals(shopId) & t.staffId.equals(staffId))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .watch();

  Stream<List<LocalStaffAction>> watchPending(String shopId, String staffId) =>
      (database.select(database.localStaffActions)
            ..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.staffId.equals(staffId) &
                  t.syncedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Future<void> discard(String shopId, String staffId, String id) =>
      database.transaction(() async {
        final deleted =
            await (database.delete(database.localStaffActions)..where(
                  (t) =>
                      t.shopId.equals(shopId) &
                      t.staffId.equals(staffId) &
                      t.id.equals(id) &
                      t.syncedAt.isNull(),
                ))
                .go();
        if (deleted > 0) {
          await (database.delete(database.syncOutbox)
                ..where((t) => t.shopId.equals(shopId) & t.entityId.equals(id)))
              .go();
        }
      });

  Future<void> refresh(LicenseSnapshot license, String staffId) async {
    final remote = await gateway.assigned(license);
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      final pending =
          await (database.select(database.localStaffActions)..where(
                (t) =>
                    t.shopId.equals(license.shopId) &
                    t.staffId.equals(staffId) &
                    t.syncedAt.isNull(),
              ))
              .get();
      final protected = pending
          .map(
            (a) =>
                (jsonDecode(a.payloadJson)
                    as Map<String, dynamic>)['bookingId'],
          )
          .toSet();
      final activeIds = remote.map((row) => row['id']).toSet();
      final cached =
          await (database.select(database.localStaffTasks)..where(
                (t) =>
                    t.shopId.equals(license.shopId) & t.staffId.equals(staffId),
              ))
              .get();
      for (final task in cached) {
        if (!activeIds.contains(task.id) && !protected.contains(task.id)) {
          await (database.delete(database.localStaffTasks)..where(
                (t) =>
                    t.id.equals(task.id) &
                    t.shopId.equals(license.shopId) &
                    t.staffId.equals(staffId),
              ))
              .go();
        }
      }
      for (final row in remote) {
        if (protected.contains(row['id'])) continue;
        await database
            .into(database.localStaffTasks)
            .insertOnConflictUpdate(
              LocalStaffTasksCompanion.insert(
                id: row['id'] as String,
                shopId: license.shopId,
                staffId: staffId,
                snapshotJson: jsonEncode(row),
                updatedAt: now,
              ),
            );
      }
    });
  }

  Future<void> addAction(
    String shopId,
    String staffId,
    String kind,
    Map<String, dynamic> data,
  ) async {
    if (!['dispatch', 'return'].contains(kind)) throw ArgumentError('kind');
    final bookingId = data['bookingId'] as String;
    final task =
        await (database.select(database.localStaffTasks)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.staffId.equals(staffId) &
                  t.id.equals(bookingId),
            ))
            .getSingleOrNull();
    if (task == null) throw StateError('Booking is not assigned');
    final old = jsonDecode(task.snapshotJson) as Map<String, dynamic>;
    if (kind == 'dispatch' && old['status'] != 'confirmed' ||
        kind == 'return' &&
            !['dispatched', 'returned'].contains(old['status'])) {
      throw StateError('Invalid booking status');
    }
    final id = const Uuid().v4();
    final now = DateTime.now().toUtc();
    final updated = {...old};
    if (kind == 'dispatch') {
      updated['status'] = 'dispatched';
      updated['dispatch'] = {
        'id': id,
        'staffName': data['staffName'],
        'dispatchedAt': data['dispatchedAt'],
        'customerRepresentative': data['customerRepresentative'],
        'lines': data['lines'],
      };
    } else {
      final counts = <String, Map<String, dynamic>>{
        for (final row in (old['returned'] as List? ?? []))
          (row as Map<String, dynamic>)['bookingItemId'] as String: row,
      };
      for (final row in data['lines'] as List) {
        final line = row as Map<String, dynamic>;
        final lineId = line['bookingItemId'] as String;
        final prior = counts[lineId];
        counts[lineId] = {
          'bookingItemId': lineId,
          'returned':
              (prior?['returned'] as int? ?? 0) +
              (line['returnedQuantity'] as int),
          'lost': (prior?['lost'] as int? ?? 0) + (line['lostQuantity'] as int),
        };
      }
      updated['returned'] = counts.values.toList();
      final sent = {
        for (final row in (updated['dispatch']['lines'] as List))
          (row as Map<String, dynamic>)['bookingItemId'] as String:
              row['quantity'] as int,
      };
      if (sent.entries.every(
        (entry) =>
            (counts[entry.key]?['returned'] as int? ?? 0) +
                (counts[entry.key]?['lost'] as int? ?? 0) ==
            entry.value,
      )) {
        updated['status'] = 'returned';
      }
    }
    await database.transaction(() async {
      await database
          .into(database.localStaffActions)
          .insert(
            LocalStaffActionsCompanion.insert(
              id: id,
              shopId: shopId,
              staffId: staffId,
              kind: kind,
              payloadJson: jsonEncode(data),
              createdAt: now,
            ),
          );
      await database
          .into(database.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              shopId: shopId,
              entityType: 'staff_$kind',
              entityId: id,
              operation: 'upsert',
              queuedAt: now,
            ),
          );
      await (database.update(database.localStaffTasks)..where(
            (t) =>
                t.id.equals(bookingId) &
                t.shopId.equals(shopId) &
                t.staffId.equals(staffId),
          ))
          .write(
            LocalStaffTasksCompanion(
              snapshotJson: Value(jsonEncode(updated)),
              updatedAt: Value(now),
            ),
          );
    });
  }

  Future<void> flush(LicenseSnapshot license, String staffId) async {
    if (StaffAuth.token == null) return;
    final actions =
        await (database.select(database.localStaffActions)
              ..where(
                (t) =>
                    t.shopId.equals(license.shopId) &
                    t.staffId.equals(staffId) &
                    t.syncedAt.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    for (final action in actions) {
      try {
        final result = await gateway.push(license, {
          'entityType': action.kind,
          'id': action.id,
          'baseVersion': 0,
          'operation': 'upsert',
          'data': jsonDecode(action.payloadJson),
        });
        if (result['status'] != 'applied') {
          await (database.update(
            database.localStaffActions,
          )..where((t) => t.id.equals(action.id))).write(
            const LocalStaffActionsCompanion(lastError: Value('conflict')),
          );
          break;
        }
        await database.transaction(() async {
          await (database.update(
            database.localStaffActions,
          )..where((t) => t.id.equals(action.id))).write(
            LocalStaffActionsCompanion(
              syncedAt: Value(DateTime.now().toUtc()),
              lastError: const Value(null),
            ),
          );
          await (database.delete(database.syncOutbox)..where(
                (t) =>
                    t.shopId.equals(license.shopId) &
                    t.entityId.equals(action.id) &
                    t.entityType.equals('staff_${action.kind}'),
              ))
              .go();
        });
      } on DioException catch (error) {
        if (error.response?.statusCode == 401) StaffAuth.token = null;
        if (error.response?.statusCode == 403) {
          await (database.update(
            database.localStaffActions,
          )..where((t) => t.id.equals(action.id))).write(
            const LocalStaffActionsCompanion(lastError: Value('permission')),
          );
        }
        break;
      } catch (_) {
        break;
      }
    }
  }
}
