import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/items/catalog_repository.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundled catalog seeds once and offline edits survive a server replay',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final catalog = CatalogRepository(database);
      const shop = '00000000-0000-4000-8000-000000000abc';
      await catalog.seed(shop);
      await catalog.seed(shop);
      final seeded = await catalog.watch(shop).first;
      expect(seeded.length, 40);
      expect((await catalog.pending(shop)).length, 40);
      final chair = seeded.firstWhere((item) => item.name == 'Plastic chair');
      await catalog.save(
        shop,
        id: chair.id,
        name: chair.name,
        unit: chair.unit,
        stockQuantity: 550,
        pricingMode: chair.pricingMode,
        rateRupees: 15,
        lossChargeRupees: 120,
      );
      expect((await catalog.get(shop, chair.id))!.stockQuantity, 550);
      expect((await catalog.pending(shop)).length, 40);
      final sync = SyncRepository(database, DriftProfileRepository(database));
      final now = DateTime.now().toUtc().toIso8601String();
      await sync.applyPage(
        shop,
        [
          {
            'version': 1,
            'entityType': 'item',
            'id': chair.id,
            'data': {
              'id': chair.id,
              'masterItemId': chair.masterItemId,
              'name': chair.name,
              'unit': chair.unit,
              'stockQuantity': 1,
              'pricingMode': chair.pricingMode,
              'rateRupees': 2,
              'lossChargeRupees': 3,
              'imagePath': chair.imagePath,
              'isActive': true,
              'createdAt': now,
              'updatedAt': now,
              'deletedAt': null,
            },
          },
        ],
        1,
        finished: true,
      );
      expect((await catalog.get(shop, chair.id))!.stockQuantity, 550);
      final pending = (await catalog.pending(
        shop,
      )).firstWhere((entry) => entry.item.id == chair.id);
      await sync.markApplied(
        shop,
        pending.row.sequence,
        itemId: chair.id,
        version: 1,
      );
      expect((await catalog.get(shop, chair.id))!.serverVersion, 0);
      await sync.applyPage(
        shop,
        [
          {
            'version': 2,
            'entityType': 'item',
            'id': chair.id,
            'data': {
              'id': chair.id,
              'masterItemId': chair.masterItemId,
              'name': chair.name,
              'unit': chair.unit,
              'stockQuantity': 550,
              'pricingMode': chair.pricingMode,
              'rateRupees': 15,
              'lossChargeRupees': 120,
              'imagePath': chair.imagePath,
              'isActive': false,
              'createdAt': now,
              'updatedAt': now,
              'deletedAt': null,
            },
          },
        ],
        2,
        finished: true,
      );
      expect((await catalog.get(shop, chair.id))!.isActive, false);
      expect((await catalog.get(shop, chair.id))!.serverVersion, 2);
      await database.batch((batch) {
        for (var index = 0; index < 510; index++) {
          batch.insert(
            database.localItems,
            LocalItemsCompanion.insert(
              id: 'custom-$index',
              shopId: shop,
              name: 'Custom $index',
              unit: 'piece',
              stockQuantity: index,
              pricingMode: 'per_event',
              rateRupees: 10,
              lossChargeRupees: 50,
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );
        }
      });
      expect((await catalog.watch(shop).first).length, 550);
    },
  );

  test(
    'admin master feed adds defaults without overwriting a shop catalog',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final catalog = CatalogRepository(database);
      const shop = '00000000-0000-4000-8000-000000000abd';
      const newId = '00000000-0000-4000-8000-000000000fff';
      await catalog.seed(shop);
      final before = await catalog.watch(shop).first;
      final chair = before.firstWhere((item) => item.name == 'Plastic chair');
      final archived = before.firstWhere(
        (item) => item.name == 'Banquet chair',
      );
      await catalog.save(
        shop,
        id: chair.id,
        name: chair.name,
        unit: chair.unit,
        stockQuantity: 12,
        pricingMode: chair.pricingMode,
        rateRupees: 44,
        lossChargeRupees: 10,
      );
      final now = DateTime.now().toUtc().toIso8601String();
      final values = [
        {
          'id': chair.masterItemId,
          'name': 'Plastic chair',
          'category': 'Seating',
          'unit': 'piece',
          'defaultRateRupees': 99,
          'defaultPricingMode': 'per_event',
          'imagePath': null,
          'updatedAt': now,
          'deletedAt': null,
        },
        {
          'id': archived.masterItemId,
          'name': 'Banquet chair',
          'category': 'Seating',
          'unit': 'piece',
          'defaultRateRupees': 25,
          'defaultPricingMode': 'per_event',
          'imagePath': null,
          'updatedAt': now,
          'deletedAt': now,
        },
        {
          'id': newId,
          'name': 'New canopy',
          'category': 'Tent',
          'unit': 'piece',
          'defaultRateRupees': 300,
          'defaultPricingMode': 'per_day',
          'imagePath': null,
          'updatedAt': now,
          'deletedAt': null,
        },
      ];
      await catalog.applyMasterFeed(shop, values);
      await catalog.seed(shop);
      expect((await catalog.get(shop, chair.id))!.rateRupees, 44);
      expect((await catalog.get(shop, archived.id))!.name, 'Banquet chair');
      final masters = await catalog.watchMasters().first;
      expect(
        masters
            .firstWhere((item) => item.id == chair.masterItemId)
            .defaultRateRupees,
        99,
      );
      expect(
        masters
            .firstWhere((item) => item.id == archived.masterItemId)
            .deletedAt,
        isNotNull,
      );
      final after = await catalog.watch(shop).first;
      expect(after.length, 41);
      expect(
        after.firstWhere((item) => item.masterItemId == newId).rateRupees,
        300,
      );
      expect((await catalog.pending(shop)).length, 41);
    },
  );
}
