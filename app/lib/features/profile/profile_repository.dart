import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import 'business_profile.dart';

abstract class ProfileRepository {
  Future<BusinessProfile?> load(String shopId);
  Future<void> seedFromServer(BusinessProfile profile);
  Future<void> saveDraft(BusinessProfile profile);
  Future<PendingProfile?> pendingDraft(String shopId);
  Future<bool> hasPending(String shopId);
  Future<void> markSynced(String shopId, int sequence);
}

class PendingProfile {
  const PendingProfile(this.profile, this.sequence);
  final BusinessProfile profile;
  final int sequence;
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.defaults();
  ref.onDispose(() => database.close());
  return database;
});

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => DriftProfileRepository(ref.watch(appDatabaseProvider)),
);

class DriftProfileRepository implements ProfileRepository {
  DriftProfileRepository(this._database);
  final AppDatabase _database;

  @override
  Future<BusinessProfile?> load(String shopId) async {
    final row = await (_database.select(
      _database.localShops,
    )..where((table) => table.id.equals(shopId))).getSingleOrNull();
    if (row == null) return null;
    return BusinessProfile(
      id: row.id,
      shopName: row.shopName,
      ownerName: row.ownerName,
      phone: row.phone,
      address: row.address,
      gstin: row.gstin,
      upiId: row.upiId,
      logoPath: row.logoPath,
      invoiceFooter: row.invoiceFooter,
      invoiceTerms: row.invoiceTerms,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  LocalShopsCompanion _companion(BusinessProfile profile) =>
      LocalShopsCompanion.insert(
        id: profile.id,
        shopId: profile.id,
        createdAt: profile.createdAt,
        updatedAt: profile.updatedAt,
        shopName: profile.shopName,
        ownerName: profile.ownerName,
        phone: profile.phone,
        address: Value(profile.address),
        gstin: Value(profile.gstin),
        upiId: Value(profile.upiId),
        logoPath: Value(profile.logoPath),
        invoiceFooter: Value(profile.invoiceFooter),
        invoiceTerms: Value(profile.invoiceTerms),
      );

  @override
  Future<void> seedFromServer(BusinessProfile profile) async {
    if (await pendingDraft(profile.id) != null) return;
    final old = await load(profile.id);
    final pendingLogo =
        await (_database.select(_database.syncOutbox)..where(
              (table) =>
                  table.shopId.equals(profile.id) &
                  table.entityType.equals('shop_logo'),
            ))
            .getSingleOrNull();
    final seeded = BusinessProfile(
      id: profile.id,
      shopName: profile.shopName,
      ownerName: profile.ownerName,
      phone: profile.phone,
      address: profile.address,
      gstin: profile.gstin,
      upiId: profile.upiId,
      logoPath: pendingLogo == null ? profile.logoPath : old?.logoPath,
      invoiceFooter: profile.invoiceFooter,
      invoiceTerms: profile.invoiceTerms,
      createdAt: old?.createdAt ?? profile.createdAt,
      updatedAt: profile.updatedAt,
    );
    await _database
        .into(_database.localShops)
        .insertOnConflictUpdate(_companion(seeded));
  }

  @override
  Future<void> saveDraft(BusinessProfile profile) =>
      _database.transaction(() async {
        final old = await load(profile.id);
        await _database
            .into(_database.localShops)
            .insertOnConflictUpdate(_companion(profile));
        await (_database.delete(_database.syncOutbox)..where(
              (table) =>
                  table.shopId.equals(profile.id) &
                  table.entityType.equals('shop'),
            ))
            .go();
        await _database
            .into(_database.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                shopId: profile.id,
                entityType: 'shop',
                entityId: profile.id,
                operation: 'upsert',
                queuedAt: DateTime.now().toUtc(),
              ),
            );
        if (old?.logoPath != profile.logoPath) {
          await (_database.delete(_database.syncOutbox)..where(
                (table) =>
                    table.shopId.equals(profile.id) &
                    table.entityType.equals('shop_logo'),
              ))
              .go();
          await _database
              .into(_database.syncOutbox)
              .insert(
                SyncOutboxCompanion.insert(
                  shopId: profile.id,
                  entityType: 'shop_logo',
                  entityId: profile.id,
                  operation: 'upsert',
                  queuedAt: DateTime.now().toUtc(),
                ),
              );
        }
      });

  @override
  Future<PendingProfile?> pendingDraft(String shopId) async {
    final queued =
        await (_database.select(_database.syncOutbox)..where(
              (table) =>
                  table.shopId.equals(shopId) & table.entityType.equals('shop'),
            ))
            .getSingleOrNull();
    final profile = queued == null ? null : await load(shopId);
    return profile == null ? null : PendingProfile(profile, queued!.sequence);
  }

  @override
  Future<bool> hasPending(String shopId) async {
    final queued =
        await (_database.select(_database.syncOutbox)
              ..where(
                (table) =>
                    table.shopId.equals(shopId) &
                    table.entityType.isIn(['shop', 'shop_logo']),
              )
              ..limit(1))
            .getSingleOrNull();
    return queued != null;
  }

  @override
  Future<void> markSynced(String shopId, int sequence) async {
    await (_database.delete(_database.syncOutbox)..where(
          (table) =>
              table.shopId.equals(shopId) &
              table.entityType.equals('shop') &
              table.sequence.equals(sequence),
        ))
        .go();
  }
}
