import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

abstract class SyncedTable extends Table {
  TextColumn get id => text()();
  TextColumn get shopId => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalShops extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get shopName => text()();
  TextColumn get ownerName => text()();
  TextColumn get phone => text()();
  TextColumn get address => text().nullable()();
  TextColumn get gstin => text().nullable()();
  TextColumn get upiId => text().nullable()();
  TextColumn get logoPath => text().nullable()();
  TextColumn get invoiceFooter => text().nullable()();
  TextColumn get invoiceTerms => text().nullable()();
}

class LocalLicenses extends SyncedTable {
  TextColumn get licenseType => text()();
  TextColumn get status => text()();
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  IntColumn get graceDays => integer()();
  DateTimeColumn get lastVerifiedAt => dateTime().nullable()();
  TextColumn get deviceId => text().nullable()();
}

class LocalStaff extends SyncedTable {
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get role => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class LocalMasterItems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get unit => text()();
  IntColumn get defaultRateRupees => integer()();
  TextColumn get defaultPricingMode => text()();
  TextColumn get imagePath => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalItems extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get masterItemId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get unit => text()();
  IntColumn get stockQuantity => integer()();
  TextColumn get pricingMode => text()();
  IntColumn get rateRupees => integer()();
  IntColumn get lossChargeRupees => integer()();
  TextColumn get imagePath => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class LocalCustomers extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
}

class LocalBookings extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get customerId => text()();
  TextColumn get venue => text().nullable()();
  TextColumn get eventType => text()();
  TextColumn get eventStartDate => text()();
  TextColumn get eventEndDate => text()();
  DateTimeColumn get deliveryAt => dateTime().nullable()();
  DateTimeColumn get expectedReturnAt => dateTime().nullable()();
  TextColumn get status => text()();
  TextColumn get cancellationReason => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get extraChargesRupees =>
      integer().withDefault(const Constant(0))();
  IntColumn get discountRupees => integer().withDefault(const Constant(0))();
  BoolColumn get gstEnabled => boolean().withDefault(const Constant(false))();
  IntColumn get gstBasisPoints => integer().withDefault(const Constant(0))();
  TextColumn get dueDate => text().nullable()();
  TextColumn get createdByStaffId => text().nullable()();
}

class LocalBookingItems extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get bookingId => text()();
  TextColumn get itemId => text().nullable()();
  TextColumn get oneOffName => text().nullable()();
  TextColumn get oneOffImagePath => text().nullable()();
  TextColumn get unit => text()();
  IntColumn get quantity => integer()();
  IntColumn get rateRupees => integer()();
  IntColumn get lossChargeRupees => integer()();
  TextColumn get pricingMode => text()();
}

class LocalDispatchRecords extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get bookingId => text()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text().withDefault(const Constant(''))();
  TextColumn get customerRepresentative => text().nullable()();
  TextColumn get proofImagePath => text().nullable()();
  DateTimeColumn get dispatchedAt => dateTime()();
}

class LocalDispatchLines extends SyncedTable {
  TextColumn get bookingId => text()();
  TextColumn get dispatchRecordId => text()();
  TextColumn get bookingItemId => text()();
  IntColumn get quantity => integer()();
}

class LocalReturnRecords extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get bookingId => text()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text().withDefault(const Constant(''))();
  DateTimeColumn get returnedAt => dateTime()();
  TextColumn get notes => text().nullable()();
}

class LocalReturnLines extends SyncedTable {
  TextColumn get bookingId => text()();
  TextColumn get returnRecordId => text()();
  TextColumn get bookingItemId => text()();
  IntColumn get returnedQuantity => integer()();
  IntColumn get damagedQuantity => integer()();
  IntColumn get lostQuantity => integer()();
  IntColumn get chargeOverrideRupees => integer().nullable()();
  BoolColumn get chargeWaived => boolean().withDefault(const Constant(false))();
}

class LocalPayments extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get bookingId => text()();
  TextColumn get kind => text()();
  IntColumn get amountRupees => integer()();
  TextColumn get mode => text()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get note => text().nullable()();
}

class LocalInvoices extends SyncedTable {
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  TextColumn get bookingId => text()();
  TextColumn get invoiceNumber => text()();
  DateTimeColumn get issuedAt => dateTime()();
  TextColumn get snapshotJson => text()();
  IntColumn get grandTotalRupees => integer()();
  IntColumn get paidRupees => integer()();
  IntColumn get dueRupees => integer()();
  TextColumn get pdfPath => text().nullable()();
}

class LocalActivityLogs extends SyncedTable {
  TextColumn get staffId => text().nullable()();
  TextColumn get action => text()();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  TextColumn get detailsJson => text()();
  DateTimeColumn get occurredAt => dateTime()();
}

// Staff sees only these operational snapshots. The server never puts prices or
// payment data in a staff assignment response.
class LocalStaffTasks extends Table {
  TextColumn get id => text()();
  TextColumn get shopId => text()();
  TextColumn get staffId => text()();
  TextColumn get snapshotJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column> get primaryKey => {id, staffId};
}

class LocalStaffActions extends Table {
  TextColumn get id => text()();
  TextColumn get shopId => text()();
  TextColumn get staffId => text()();
  TextColumn get kind => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

class SyncOutbox extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get shopId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  DateTimeColumn get queuedAt => dateTime()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
}

class SyncStates extends Table {
  TextColumn get shopId => text()();
  IntColumn get cursor => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastSuccessAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {shopId};
}

@DriftDatabase(
  tables: [
    LocalShops,
    LocalLicenses,
    LocalStaff,
    LocalMasterItems,
    LocalItems,
    LocalCustomers,
    LocalBookings,
    LocalBookingItems,
    LocalDispatchRecords,
    LocalDispatchLines,
    LocalReturnRecords,
    LocalReturnLines,
    LocalPayments,
    LocalInvoices,
    LocalActivityLogs,
    LocalStaffTasks,
    LocalStaffActions,
    SyncOutbox,
    SyncStates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  AppDatabase.defaults()
    : super(
        driftDatabase(
          name: 'tentbook',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.dart.js'),
          ),
        ),
      );

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(localShops, localShops.serverVersion);
        await m.addColumn(localCustomers, localCustomers.serverVersion);
        await m.createTable(syncStates);
      }
      if (from < 3) {
        await m.addColumn(localItems, localItems.serverVersion);
      }
      if (from < 4) {
        await m.addColumn(localBookings, localBookings.serverVersion);
      }
      if (from < 5) {
        await m.addColumn(localBookingItems, localBookingItems.serverVersion);
      }
      if (from < 6) {
        await m.addColumn(
          localDispatchRecords,
          localDispatchRecords.serverVersion,
        );
        await m.addColumn(localDispatchRecords, localDispatchRecords.staffName);
      }
      if (from < 7) {
        await m.addColumn(localReturnRecords, localReturnRecords.serverVersion);
        await m.addColumn(localReturnRecords, localReturnRecords.staffName);
      }
      if (from < 8) {
        await m.addColumn(localPayments, localPayments.serverVersion);
      }
      if (from < 9) {
        await m.addColumn(localInvoices, localInvoices.serverVersion);
      }
      if (from < 10) {
        await m.createTable(localStaffTasks);
        await m.createTable(localStaffActions);
      }
    },
  );
}
