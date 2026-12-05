import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/features/bookings/booking_item_repository.dart';
import 'package:tentbook_app/features/bookings/booking_repository.dart';
import 'package:tentbook_app/features/dispatch/dispatch_repository.dart';
import 'package:tentbook_app/features/profile/profile_repository.dart';
import 'package:tentbook_app/features/sync/backup_service.dart';
import 'package:tentbook_app/features/sync/sync_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shop = '00000000-0000-4000-8000-000000000abc';

  test('offline dispatch stores counted lines and survives backup', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final now = DateTime.utc(2025, 1, 1);
    await database
        .into(database.localShops)
        .insert(
          LocalShopsCompanion.insert(
            id: shop,
            shopId: shop,
            shopName: 'Tent House',
            ownerName: 'Owner',
            phone: '9876543210',
            createdAt: now,
            updatedAt: now,
          ),
        );
    final sync = SyncRepository(database, DriftProfileRepository(database));
    final customer = await sync.saveCustomer(shop, name: 'Meera');
    final bookings = BookingRepository(database);
    final booking = await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-10',
        endDate: '2027-01-12',
      ),
    );
    final bookingItems = BookingItemRepository(database);
    final lineId = await bookingItems.saveOneOff(
      shop,
      booking,
      name: 'Special table',
      unit: 'piece',
      quantity: 5,
      rateRupees: 100,
      pricingMode: 'per_event',
    );
    await bookings.save(
      shop,
      BookingDraft(
        customerId: customer,
        eventType: 'wedding',
        startDate: '2027-01-10',
        endDate: '2027-01-12',
        status: 'confirmed',
      ),
      id: booking,
    );
    final dispatches = DispatchRepository(database);
    await expectLater(
      dispatches.dispatch(
        shop,
        booking,
        representative: 'Meera',
        counts: [DispatchCount(lineId, 1)],
        canWrite: false,
      ),
      throwsStateError,
    );
    await expectLater(
      dispatches.dispatch(
        shop,
        booking,
        representative: 'Meera',
        counts: [DispatchCount(lineId, 6)],
        canWrite: true,
      ),
      throwsStateError,
    );
    expect(await dispatches.forBooking(shop, booking), isNull);
    final id = await dispatches.dispatch(
      shop,
      booking,
      representative: 'Meera',
      counts: [DispatchCount(lineId, 4)],
      canWrite: true,
    );
    final record = (await dispatches.forBooking(shop, booking))!;
    expect(record.id, id);
    expect(record.staffName, 'Owner');
    expect(record.customerRepresentative, 'Meera');
    expect(record.dispatchedAt.isAfter(now), isTrue);
    expect((await dispatches.lines(shop, id)).single.quantity, 4);
    expect((await bookings.get(shop, booking))!.status, 'dispatched');
    expect((await dispatches.pending(shop)).single.row.entityType, 'dispatch');
    await expectLater(
      dispatches.dispatch(
        shop,
        booking,
        representative: 'Meera',
        counts: [DispatchCount(lineId, 1)],
        canWrite: true,
      ),
      throwsStateError,
    );

    final backup = await BackupService(database).export(shop);
    final restored = AppDatabase(NativeDatabase.memory());
    addTearDown(restored.close);
    await BackupService(restored).restore(backup, shop);
    expect(
      (await DispatchRepository(restored).forBooking(shop, booking))!.id,
      id,
    );
    expect(
      (await DispatchRepository(restored).lines(shop, id)).single.quantity,
      4,
    );
    expect((await DispatchRepository(restored).pending(shop)).length, 1);
  });
}
