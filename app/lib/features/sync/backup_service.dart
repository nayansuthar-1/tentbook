import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../profile/profile_repository.dart';

const _tables = [
  'local_shops',
  'local_staff',
  'local_items',
  'local_customers',
  'local_bookings',
  'local_booking_items',
  'local_dispatch_records',
  'local_dispatch_lines',
  'local_return_records',
  'local_return_lines',
  'local_payments',
  'local_invoices',
  'local_activity_logs',
  'local_staff_tasks',
  'local_staff_actions',
  'sync_outbox',
  'sync_states',
];

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(appDatabaseProvider)),
);

class BackupPreview {
  const BackupPreview(this.shopId, this.createdAt, this.recordCount);
  final String shopId;
  final DateTime createdAt;
  final int recordCount;
}

class BackupService {
  BackupService(this.database);
  final AppDatabase database;
  static const maxBytes = 30 * 1024 * 1024;

  Future<Uint8List> export(String shopId) async {
    final tables = <String, dynamic>{};
    for (final table in _tables) {
      final rows = await database
          .customSelect(
            'SELECT * FROM "$table" WHERE shop_id = ?',
            variables: [Variable.withString(shopId)],
          )
          .get();
      tables[table] = rows
          .map(
            (row) => row.data.map(
              (key, value) => MapEntry(
                key,
                value is DateTime
                    ? value.millisecondsSinceEpoch ~/ 1000
                    : value is bool
                    ? (value ? 1 : 0)
                    : value,
              ),
            ),
          )
          .toList();
    }
    final bytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'tentbook-backup-v1',
          'schemaVersion': database.schemaVersion,
          'shopId': shopId,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'tables': tables,
        }),
      ),
    );
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup exceeds 30 MB');
    }
    return bytes;
  }

  Map<String, dynamic> _decode(Uint8List bytes, String shopId) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Invalid backup size');
    }
    final root = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (root['format'] != 'tentbook-backup-v1' ||
        (root['schemaVersion'] is! int ||
            root['schemaVersion'] < 2 ||
            root['schemaVersion'] > database.schemaVersion) ||
        root['shopId'] != shopId) {
      throw const FormatException('Backup format or shop mismatch');
    }
    final tables = root['tables'] as Map<String, dynamic>;
    final expected = root['schemaVersion'] < 10
        ? _tables.where(
            (name) =>
                name != 'local_staff_tasks' && name != 'local_staff_actions',
          )
        : _tables;
    if (tables.length != expected.length ||
        !expected.every((name) => tables[name] is List)) {
      throw const FormatException('Incomplete backup');
    }
    for (final table in expected) {
      for (final value in tables[table] as List) {
        if (value is! Map<String, dynamic> || value['shop_id'] != shopId) {
          throw const FormatException('Invalid backup row');
        }
        if (table == 'local_shops' && value['id'] != shopId) {
          throw const FormatException('Backup shop mismatch');
        }
      }
    }
    DateTime.parse(root['createdAt'] as String);
    return root;
  }

  BackupPreview preview(Uint8List bytes, String shopId) {
    final root = _decode(bytes, shopId);
    final tables = root['tables'] as Map<String, dynamic>;
    return BackupPreview(
      shopId,
      DateTime.parse(root['createdAt'] as String),
      _tables.fold(
        0,
        (sum, table) => sum + ((tables[table] as List?)?.length ?? 0),
      ),
    );
  }

  Future<void> restore(Uint8List bytes, String shopId) async {
    final root = _decode(bytes, shopId);
    final tables = root['tables'] as Map<String, dynamic>;
    await database.transaction(() async {
      for (final table in _tables) {
        final columnRows = await database
            .customSelect('PRAGMA table_info("$table")')
            .get();
        final columns = columnRows
            .map((row) => row.read<String>('name'))
            .toList();
        await database.customStatement(
          'DELETE FROM "$table" WHERE shop_id = ?',
          [shopId],
        );
        for (final record in (tables[table] as List?) ?? const []) {
          final row = {...record as Map<String, dynamic>};
          if (root['schemaVersion'] == 2 && table == 'local_items') {
            row['server_version'] = 0;
          }
          if ((root['schemaVersion'] as int) < 4 && table == 'local_bookings') {
            row['server_version'] = 0;
          }
          if ((root['schemaVersion'] as int) < 5 &&
              table == 'local_booking_items') {
            row['server_version'] = 0;
          }
          if ((root['schemaVersion'] as int) < 6 &&
              table == 'local_dispatch_records') {
            row['server_version'] = 0;
            row['staff_name'] = '';
          }
          if ((root['schemaVersion'] as int) < 7 &&
              table == 'local_return_records') {
            row['server_version'] = 0;
            row['staff_name'] = '';
          }
          if ((root['schemaVersion'] as int) < 8 && table == 'local_payments') {
            row['server_version'] = 0;
          }
          if ((root['schemaVersion'] as int) < 9 && table == 'local_invoices') {
            row['server_version'] = 0;
          }
          if (row.keys.any((key) => !columns.contains(key)) ||
              columns.any((key) => !row.containsKey(key)) ||
              row.values.any(
                (value) => value != null && value is! String && value is! int,
              )) {
            throw const FormatException('Invalid backup columns');
          }
          final names = columns.map((name) => '"$name"').join(', ');
          final marks = List.filled(columns.length, '?').join(', ');
          await database.customStatement(
            'INSERT INTO "$table" ($names) VALUES ($marks)',
            columns.map((name) => row[name]).toList(),
          );
        }
      }
    });
  }
}
