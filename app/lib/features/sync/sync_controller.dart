import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/business_profile.dart';
import '../items/catalog_repository.dart';
import '../bookings/booking_repository.dart';
import '../bookings/booking_item_repository.dart';
import '../dispatch/dispatch_repository.dart';
import '../returns/return_repository.dart';
import '../finance/finance_repository.dart';
import '../staff/staff_auth.dart';
import 'sync_repository.dart';

class SyncStatus {
  const SyncStatus({this.busy = false, this.error, this.lastRunAt});
  final bool busy;
  final String? error;
  final DateTime? lastRunAt;
}

abstract class SyncGateway {
  Future<BusinessProfile> uploadLogo(
    String key,
    String deviceId,
    String? logoData,
  );
  Future<List<Map<String, dynamic>>> push(
    String key,
    String deviceId,
    List<Map<String, dynamic>> changes,
  );
  Future<Map<String, dynamic>> pull(String key, String deviceId, int cursor);
}

class HttpSyncGateway implements SyncGateway {
  HttpSyncGateway({String? baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl:
              baseUrl ??
              const String.fromEnvironment(
                'API_BASE_URL',
                defaultValue: 'http://localhost:3000',
              ),
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
  final Dio _dio;

  Options _auth(String key, String deviceId) => Options(
    headers: {
      'Authorization': 'License $key',
      'X-Device-ID': deviceId,
      if (StaffAuth.token != null) 'X-Staff-Token': StaffAuth.token,
    },
  );

  @override
  Future<BusinessProfile> uploadLogo(
    String key,
    String deviceId,
    String? logoData,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/v1/app/profile/logo',
      data: {'logoData': logoData},
      options: _auth(key, deviceId),
    );
    return BusinessProfile.fromServer(
      response.data!['profile'] as Map<String, dynamic>,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> push(
    String key,
    String deviceId,
    List<Map<String, dynamic>> changes,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/sync/push',
      data: {'changes': changes},
      options: _auth(key, deviceId),
    );
    return (response.data!['results'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> pull(
    String key,
    String deviceId,
    int cursor,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/sync/pull',
      queryParameters: {'cursor': cursor, 'limit': 100},
      options: _auth(key, deviceId),
    );
    return response.data!;
  }
}

final syncGatewayProvider = Provider<SyncGateway>((ref) => HttpSyncGateway());
final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

class SyncController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus();

  Future<void> run({
    required String shopId,
    required String key,
    required String deviceId,
  }) async {
    if (state.busy) return;
    state = const SyncStatus(busy: true);
    final repository = ref.read(syncRepositoryProvider);
    final gateway = ref.read(syncGatewayProvider);
    int? attemptedSequence;
    try {
      final logo = await repository.pendingLogo(shopId);
      if (logo != null) {
        attemptedSequence = logo.row.sequence;
        final profile = await gateway.uploadLogo(key, deviceId, logo.logoData);
        await repository.markApplied(shopId, logo.row.sequence);
        await repository.profiles.seedFromServer(profile);
        attemptedSequence = null;
      }
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await repository.pendingCustomers(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) {
          throw const FormatException('Too many pending sync batches');
        }
        final changes = pending
            .map(
              (item) => {
                'entityType': 'customer',
                'id': item.customer.id,
                'baseVersion': item.customer.serverVersion,
                'operation': item.row.operation,
                if (item.row.operation == 'upsert')
                  'data': {
                    'name': item.customer.name,
                    'phone': item.customer.phone,
                    'address': item.customer.address,
                  },
              },
            )
            .toList();
        attemptedSequence = pending.first.row.sequence;
        final results = await gateway.push(key, deviceId, changes);
        attemptedSequence = null;
        if (results.length != pending.length) {
          throw const FormatException('Sync response length');
        }
        for (var index = 0; index < pending.length; index++) {
          final item = pending[index];
          final result = results[index];
          if (result['id'] != item.customer.id) {
            throw const FormatException('Sync response ID');
          }
          if (result['status'] == 'applied') {
            await repository.markApplied(
              shopId,
              item.row.sequence,
              customerId: item.customer.id,
              version: result['version'] as int,
            );
          } else if (result['status'] == 'conflict') {
            await repository.markConflict(
              shopId,
              item.row.sequence,
              item.customer.id,
              result['version'] as int,
            );
          } else {
            throw const FormatException('Sync response status');
          }
        }
      }
      final catalog = ref.read(catalogRepositoryProvider);
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await catalog.pending(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) throw const FormatException('Too many item batches');
        final selected = <PendingItem>[];
        final changes = <Map<String, dynamic>>[];
        for (final entry in pending) {
          final item = entry.item;
          final change = <String, dynamic>{
            'entityType': 'item',
            'id': item.id,
            'baseVersion': item.serverVersion,
            'operation': entry.row.operation,
            if (entry.row.operation == 'upsert')
              'data': {
                'masterItemId': item.masterItemId,
                'name': item.name,
                'unit': item.unit,
                'stockQuantity': item.stockQuantity,
                'pricingMode': item.pricingMode,
                'rateRupees': item.rateRupees,
                'lossChargeRupees': item.lossChargeRupees,
                'imagePath': item.imagePath,
                'isActive': item.isActive,
              },
          };
          final candidate = [...changes, change];
          if (selected.isNotEmpty &&
              utf8.encode(jsonEncode({'changes': candidate})).length > 720000) {
            break;
          }
          selected.add(entry);
          changes.add(change);
        }
        attemptedSequence = selected.first.row.sequence;
        final results = await gateway.push(key, deviceId, changes);
        attemptedSequence = null;
        if (results.length != selected.length) {
          throw const FormatException('Item sync response length');
        }
        for (var index = 0; index < selected.length; index++) {
          final entry = selected[index];
          final result = results[index];
          if (result['id'] != entry.item.id) {
            throw const FormatException('Item sync response ID');
          }
          if (result['status'] == 'applied') {
            await repository.markApplied(
              shopId,
              entry.row.sequence,
              itemId: entry.item.id,
              version: result['version'] as int,
            );
          } else if (result['status'] == 'conflict') {
            await repository.markConflict(
              shopId,
              entry.row.sequence,
              entry.item.id,
              result['version'] as int,
              entityType: 'item',
            );
          } else {
            throw const FormatException('Item sync response status');
          }
        }
      }
      final bookings = ref.read(bookingRepositoryProvider);
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await bookings.pending(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) {
          throw const FormatException('Too many booking batches');
        }
        final changes = pending.map((entry) {
          final booking = entry.booking;
          return <String, dynamic>{
            'entityType': 'booking',
            'id': booking.id,
            'baseVersion': booking.serverVersion,
            'operation': entry.row.operation,
            if (entry.row.operation == 'upsert')
              'data': {
                'customerId': booking.customerId,
                'venue': booking.venue,
                'eventType': booking.eventType,
                'eventStartDate': booking.eventStartDate,
                'eventEndDate': booking.eventEndDate,
                'deliveryAt': booking.deliveryAt?.toUtc().toIso8601String(),
                'expectedReturnAt': booking.expectedReturnAt
                    ?.toUtc()
                    .toIso8601String(),
                'status': ['dispatched', 'returned'].contains(booking.status)
                    ? 'confirmed'
                    : booking.status,
                'cancellationReason': booking.cancellationReason,
                'notes': booking.notes,
              },
          };
        }).toList();
        attemptedSequence = pending.first.row.sequence;
        final results = await gateway.push(key, deviceId, changes);
        attemptedSequence = null;
        if (results.length != pending.length) {
          throw const FormatException('Booking sync response length');
        }
        for (var index = 0; index < pending.length; index++) {
          final entry = pending[index];
          final result = results[index];
          if (result['id'] != entry.booking.id) {
            throw const FormatException('Booking sync response ID');
          }
          if (result['status'] == 'applied') {
            await repository.markApplied(
              shopId,
              entry.row.sequence,
              bookingId: entry.booking.id,
              version: result['version'] as int,
            );
          } else if (result['status'] == 'conflict') {
            await repository.markConflict(
              shopId,
              entry.row.sequence,
              entry.booking.id,
              result['version'] as int,
              entityType: 'booking',
            );
          } else {
            throw const FormatException('Booking sync response status');
          }
        }
      }
      final bookingItems = ref.read(bookingItemRepositoryProvider);
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await bookingItems.pending(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) {
          throw const FormatException('Too many booking item batches');
        }
        final selected = <PendingBookingItem>[];
        final changes = <Map<String, dynamic>>[];
        for (final entry in pending) {
          final line = entry.line;
          final change = <String, dynamic>{
            'entityType': 'booking_item',
            'id': line.id,
            'baseVersion': line.serverVersion,
            'operation': entry.row.operation,
            if (entry.row.operation == 'upsert')
              'data': {
                'bookingId': line.bookingId,
                'itemId': line.itemId,
                'oneOffName': line.oneOffName,
                'oneOffImagePath': line.oneOffImagePath,
                'unit': line.unit,
                'quantity': line.quantity,
                'rateRupees': line.rateRupees,
                'lossChargeRupees': line.lossChargeRupees,
                'pricingMode': line.pricingMode,
              },
          };
          final candidate = [...changes, change];
          if (selected.isNotEmpty &&
              utf8.encode(jsonEncode({'changes': candidate})).length > 720000) {
            break;
          }
          selected.add(entry);
          changes.add(change);
        }
        attemptedSequence = selected.first.row.sequence;
        final results = await gateway.push(key, deviceId, changes);
        attemptedSequence = null;
        if (results.length != selected.length) {
          throw const FormatException('Booking item sync response length');
        }
        for (var index = 0; index < selected.length; index++) {
          final entry = selected[index];
          final result = results[index];
          if (result['id'] != entry.line.id) {
            throw const FormatException('Booking item sync response ID');
          }
          if (result['status'] == 'applied') {
            await repository.markApplied(
              shopId,
              entry.row.sequence,
              bookingItemId: entry.line.id,
              version: result['version'] as int,
            );
          } else if (result['status'] == 'conflict') {
            await repository.markConflict(
              shopId,
              entry.row.sequence,
              entry.line.id,
              result['version'] as int,
              entityType: 'booking_item',
            );
          } else {
            throw const FormatException('Booking item sync response status');
          }
        }
      }
      final dispatches = ref.read(dispatchRepositoryProvider);
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await dispatches.pending(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) {
          throw const FormatException('Too many dispatch batches');
        }
        final entry = pending.first;
        final record = entry.record;
        attemptedSequence = entry.row.sequence;
        final results = await gateway.push(key, deviceId, [
          {
            'entityType': 'dispatch',
            'id': record.id,
            'baseVersion': record.serverVersion,
            'operation': 'upsert',
            'data': {
              'bookingId': record.bookingId,
              'staffName': record.staffName,
              'customerRepresentative': record.customerRepresentative,
              'proofImagePath': record.proofImagePath,
              'dispatchedAt': record.dispatchedAt.toUtc().toIso8601String(),
              'lines': [
                for (final line in entry.lines)
                  {
                    'id': line.id,
                    'bookingItemId': line.bookingItemId,
                    'quantity': line.quantity,
                  },
              ],
            },
          },
        ]);
        attemptedSequence = null;
        if (results.length != 1 || results.first['id'] != record.id) {
          throw const FormatException('Dispatch sync response');
        }
        final result = results.first;
        if (result['status'] == 'applied') {
          await repository.markApplied(
            shopId,
            entry.row.sequence,
            dispatchId: record.id,
            version: result['version'] as int,
          );
        } else if (result['status'] == 'conflict') {
          await repository.markConflict(
            shopId,
            entry.row.sequence,
            record.id,
            result['version'] as int,
            entityType: 'dispatch',
          );
        } else {
          throw const FormatException('Dispatch sync status');
        }
      }
      final returns = ref.read(returnRepositoryProvider);
      for (var batch = 0; batch < 1000; batch++) {
        final pending = await returns.pending(shopId);
        if (pending.isEmpty) break;
        if (batch == 999) {
          throw const FormatException('Too many return batches');
        }
        final entry = pending.first;
        final record = entry.record;
        attemptedSequence = entry.row.sequence;
        final results = await gateway.push(key, deviceId, [
          {
            'entityType': 'return',
            'id': record.id,
            'baseVersion': record.serverVersion,
            'operation': 'upsert',
            'data': {
              'bookingId': record.bookingId,
              'staffName': record.staffName,
              'returnedAt': record.returnedAt.toUtc().toIso8601String(),
              'notes': record.notes,
              'lines': [
                for (final line in entry.lines)
                  {
                    'id': line.id,
                    'bookingItemId': line.bookingItemId,
                    'returnedQuantity': line.returnedQuantity,
                    'damagedQuantity': line.damagedQuantity,
                    'lostQuantity': line.lostQuantity,
                    'chargeOverrideRupees': line.chargeOverrideRupees,
                    'chargeWaived': line.chargeWaived,
                  },
              ],
            },
          },
        ]);
        attemptedSequence = null;
        if (results.length != 1 || results.first['id'] != record.id) {
          throw const FormatException('Return sync response');
        }
        final result = results.first;
        if (result['status'] == 'applied') {
          await repository.markApplied(
            shopId,
            entry.row.sequence,
            returnId: record.id,
            version: result['version'] as int,
          );
        } else if (result['status'] == 'conflict') {
          await repository.markConflict(
            shopId,
            entry.row.sequence,
            record.id,
            result['version'] as int,
            entityType: 'return',
          );
        } else {
          throw const FormatException('Return sync status');
        }
      }
      final finance = ref.read(financeRepositoryProvider);
      for (final type in ['booking_finance', 'payment', 'invoice']) {
        for (var batch = 0; batch < 1000; batch++) {
          final pending = await finance.pending(shopId, type);
          if (pending.isEmpty) break;
          if (batch == 999) {
            throw const FormatException('Too many finance batches');
          }
          final row = pending.first;
          final data = await finance.syncData(shopId, type, row.entityId);
          if (data == null) {
            await repository.markApplied(shopId, row.sequence);
            continue;
          }
          attemptedSequence = row.sequence;
          final results = await gateway.push(key, deviceId, [
            {
              'entityType': type,
              'id': row.entityId,
              'baseVersion': 0,
              'operation': 'upsert',
              'data': data,
            },
          ]);
          attemptedSequence = null;
          if (results.length != 1 || results.first['id'] != row.entityId) {
            throw const FormatException('Finance sync response');
          }
          final result = results.first;
          if (result['status'] == 'applied') {
            await repository.markApplied(
              shopId,
              row.sequence,
              financeBookingId: type == 'booking_finance' ? row.entityId : null,
              paymentId: type == 'payment' ? row.entityId : null,
              invoiceId: type == 'invoice' ? row.entityId : null,
              version: result['version'] as int,
            );
          } else if (result['status'] == 'conflict') {
            await repository.markConflict(
              shopId,
              row.sequence,
              row.entityId,
              result['version'] as int,
              entityType: type,
            );
          } else {
            throw const FormatException('Finance sync status');
          }
        }
      }
      var cursor = await repository.cursor(shopId);
      for (var page = 0; page < 1000; page++) {
        final response = await gateway.pull(key, deviceId, cursor);
        final changes = (response['changes'] as List)
            .cast<Map<String, dynamic>>();
        final next = response['nextCursor'] as int;
        final hasMore = response['hasMore'] as bool;
        if (next < cursor || (hasMore && next == cursor)) {
          throw const FormatException('Invalid sync cursor');
        }
        await repository.applyPage(shopId, changes, next, finished: !hasMore);
        cursor = next;
        if (!hasMore) break;
        if (page == 999) {
          throw const FormatException('Too many sync pages');
        }
      }
      state = SyncStatus(lastRunAt: DateTime.now().toUtc());
    } catch (error) {
      if (attemptedSequence != null) {
        try {
          await repository.markFailure(shopId, attemptedSequence);
        } catch (_) {
          // The original error still describes the failed sync attempt.
        }
      }
      state = SyncStatus(
        error: error is DioException ? 'network' : 'sync_failed',
      );
    }
  }
}
