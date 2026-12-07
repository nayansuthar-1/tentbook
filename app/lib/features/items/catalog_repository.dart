import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(appDatabaseProvider)),
);

class PendingItem {
  const PendingItem(this.row, this.item);
  final SyncOutboxData row;
  final LocalItem item;
}

class CatalogRepository {
  CatalogRepository(this.database);
  final AppDatabase database;

  Future<void> seed(String shopId) async {
    final source =
        jsonDecode(await rootBundle.loadString('assets/catalog/items.json'))
            as List<dynamic>;
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      for (final value in source) {
        final data = value as Map<String, dynamic>;
        final masterId = data['id'] as String;
        final existingMaster = await (database.select(
          database.localMasterItems,
        )..where((row) => row.id.equals(masterId))).getSingleOrNull();
        if (existingMaster == null) {
          await database
              .into(database.localMasterItems)
              .insert(
                LocalMasterItemsCompanion.insert(
                  id: masterId,
                  name: data['name'] as String,
                  category: data['category'] as String,
                  unit: data['unit'] as String,
                  defaultRateRupees: data['rate'] as int,
                  defaultPricingMode: data['mode'] as String,
                  imagePath: Value(data['image'] as String),
                  updatedAt: now,
                ),
              );
        }
        if (existingMaster?.deletedAt != null) continue;
        final itemId = const Uuid().v5(
          Namespace.url.value,
          '$shopId/$masterId',
        );
        final exists =
            await (database.select(database.localItems)
                  ..where((t) => t.id.equals(itemId) & t.shopId.equals(shopId)))
                .getSingleOrNull();
        if (exists != null) continue;
        await database
            .into(database.localItems)
            .insert(
              LocalItemsCompanion.insert(
                id: itemId,
                shopId: shopId,
                masterItemId: Value(masterId),
                name: data['name'] as String,
                unit: data['unit'] as String,
                stockQuantity: 0,
                pricingMode: data['mode'] as String,
                rateRupees: data['rate'] as int,
                lossChargeRupees: 0,
                imagePath: Value(data['image'] as String),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await _queue(shopId, itemId, 'upsert');
      }
    });
  }

  Stream<List<LocalMasterItem>> watchMasters() =>
      database.select(database.localMasterItems).watch();

  Future<void> applyMasterFeed(String shopId, List<dynamic> values) async {
    await database.transaction(() async {
      for (final value in values) {
        final data = value as Map<String, dynamic>;
        final masterId = data['id'] as String;
        final archived = data['deletedAt'] as String?;
        await database
            .into(database.localMasterItems)
            .insertOnConflictUpdate(
              LocalMasterItemsCompanion.insert(
                id: masterId,
                name: data['name'] as String,
                category: data['category'] as String,
                unit: data['unit'] as String,
                defaultRateRupees: data['defaultRateRupees'] as int,
                defaultPricingMode: data['defaultPricingMode'] as String,
                imagePath: Value(data['imagePath'] as String?),
                updatedAt: DateTime.parse(data['updatedAt'] as String),
                deletedAt: Value(
                  archived == null ? null : DateTime.parse(archived),
                ),
              ),
            );
        if (archived != null) continue;
        final itemId = const Uuid().v5(
          Namespace.url.value,
          '$shopId/$masterId',
        );
        final exists =
            await (database.select(database.localItems)..where(
                  (row) => row.id.equals(itemId) & row.shopId.equals(shopId),
                ))
                .getSingleOrNull();
        if (exists != null) continue;
        final now = DateTime.now().toUtc();
        await database
            .into(database.localItems)
            .insert(
              LocalItemsCompanion.insert(
                id: itemId,
                shopId: shopId,
                masterItemId: Value(masterId),
                name: data['name'] as String,
                unit: data['unit'] as String,
                stockQuantity: 0,
                pricingMode: data['defaultPricingMode'] as String,
                rateRupees: data['defaultRateRupees'] as int,
                lossChargeRupees: 0,
                imagePath: Value(data['imagePath'] as String?),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await _queue(shopId, itemId, 'upsert');
      }
    });
  }

  Stream<List<LocalItem>> watch(String shopId) =>
      (database.select(database.localItems)
            ..where((t) => t.shopId.equals(shopId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.name)]))
          .watch();

  Future<LocalItem?> get(String shopId, String id) => (database.select(
    database.localItems,
  )..where((t) => t.shopId.equals(shopId) & t.id.equals(id))).getSingleOrNull();

  Future<String> save(
    String shopId, {
    String? id,
    String? masterItemId,
    required String name,
    required String unit,
    required int stockQuantity,
    required String pricingMode,
    required int rateRupees,
    required int lossChargeRupees,
    String? imagePath,
    bool isActive = true,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 160 ||
        unit.trim().isEmpty ||
        unit.trim().length > 40 ||
        stockQuantity < 0 ||
        stockQuantity > 1000000 ||
        !['per_day', 'per_event'].contains(pricingMode) ||
        rateRupees < 0 ||
        rateRupees > 1000000000 ||
        lossChargeRupees < 0 ||
        lossChargeRupees > 1000000000 ||
        (imagePath?.length ?? 0) > 700000) {
      throw ArgumentError('Invalid item details');
    }
    final itemId = id ?? const Uuid().v4();
    final now = DateTime.now().toUtc();
    await database.transaction(() async {
      final old = await get(shopId, itemId);
      await database
          .into(database.localItems)
          .insertOnConflictUpdate(
            LocalItemsCompanion.insert(
              id: itemId,
              shopId: shopId,
              masterItemId: Value(masterItemId ?? old?.masterItemId),
              name: name.trim(),
              unit: unit.trim(),
              stockQuantity: stockQuantity,
              pricingMode: pricingMode,
              rateRupees: rateRupees,
              lossChargeRupees: lossChargeRupees,
              imagePath: Value(imagePath ?? old?.imagePath),
              isActive: Value(isActive),
              serverVersion: Value(old?.serverVersion ?? 0),
              createdAt: old?.createdAt ?? now,
              updatedAt: now,
              deletedAt: const Value(null),
            ),
          );
      await _queue(shopId, itemId, 'upsert');
    });
    return itemId;
  }

  Future<void> _queue(String shopId, String id, String operation) async {
    await (database.delete(database.syncOutbox)..where(
          (t) =>
              t.shopId.equals(shopId) &
              t.entityType.equals('item') &
              t.entityId.equals(id),
        ))
        .go();
    await database
        .into(database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            shopId: shopId,
            entityType: 'item',
            entityId: id,
            operation: operation,
            queuedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<List<PendingItem>> pending(String shopId) async {
    final rows =
        await (database.select(database.syncOutbox)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.entityType.equals('item') &
                    t.lastError.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sequence)])
              ..limit(50))
            .get();
    final result = <PendingItem>[];
    for (final row in rows) {
      final item = await get(shopId, row.entityId);
      if (item != null) result.add(PendingItem(row, item));
    }
    return result;
  }

  Future<List<PendingItem>> conflicts(String shopId) async {
    final rows =
        await (database.select(database.syncOutbox)..where(
              (t) =>
                  t.shopId.equals(shopId) &
                  t.entityType.equals('item') &
                  t.lastError.equals('conflict'),
            ))
            .get();
    final result = <PendingItem>[];
    for (final row in rows) {
      final item = await get(shopId, row.entityId);
      if (item != null) result.add(PendingItem(row, item));
    }
    return result;
  }
}
