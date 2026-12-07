import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../staff/staff_auth.dart';

import '../profile/business_profile.dart';
import '../profile/profile_repository.dart';
import '../sync/sync_controller.dart';

enum LicenseAccess { needsActivation, active, offlineGrace, readOnly }

class LicenseSnapshot {
  const LicenseSnapshot({
    required this.licenseKey,
    required this.phone,
    required this.deviceId,
    required this.shopId,
    required this.licenseType,
    required this.startsAt,
    required this.expiresAt,
    required this.graceDays,
    required this.checkedAt,
    required this.lastObservedAt,
    this.denialReason,
    this.forceUpdateMessage,
  });

  final String licenseKey;
  final String phone;
  final String deviceId;
  final String shopId;
  final String licenseType;
  final DateTime startsAt;
  final DateTime? expiresAt;
  final int graceDays;
  final DateTime checkedAt;
  final DateTime lastObservedAt;
  final String? denialReason;
  final String? forceUpdateMessage;

  Map<String, dynamic> toJson() => {
    'licenseKey': licenseKey,
    'phone': phone,
    'deviceId': deviceId,
    'shopId': shopId,
    'licenseType': licenseType,
    'startsAt': startsAt.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'graceDays': graceDays,
    'checkedAt': checkedAt.toIso8601String(),
    'lastObservedAt': lastObservedAt.toIso8601String(),
    'denialReason': denialReason,
    'forceUpdateMessage': forceUpdateMessage,
  };

  factory LicenseSnapshot.fromJson(Map<String, dynamic> json) =>
      LicenseSnapshot(
        licenseKey: json['licenseKey'] as String,
        phone: json['phone'] as String,
        deviceId: json['deviceId'] as String,
        shopId: json['shopId'] as String,
        licenseType: json['licenseType'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        expiresAt: json['expiresAt'] == null
            ? null
            : DateTime.parse(json['expiresAt'] as String),
        graceDays: json['graceDays'] as int,
        checkedAt: DateTime.parse(json['checkedAt'] as String),
        lastObservedAt: DateTime.parse(json['lastObservedAt'] as String),
        denialReason: json['denialReason'] as String?,
        forceUpdateMessage: json['forceUpdateMessage'] as String?,
      );

  LicenseSnapshot observedAt(
    DateTime now, {
    String? reason,
    bool keepReason = true,
  }) => LicenseSnapshot(
    licenseKey: licenseKey,
    phone: phone,
    deviceId: deviceId,
    shopId: shopId,
    licenseType: licenseType,
    startsAt: startsAt,
    expiresAt: expiresAt,
    graceDays: graceDays,
    checkedAt: checkedAt,
    lastObservedAt: now,
    denialReason: keepReason ? denialReason : reason,
    forceUpdateMessage: forceUpdateMessage,
  );

  LicenseSnapshot withPhone(String value) => LicenseSnapshot(
    licenseKey: licenseKey,
    phone: value,
    deviceId: deviceId,
    shopId: shopId,
    licenseType: licenseType,
    startsAt: startsAt,
    expiresAt: expiresAt,
    graceDays: graceDays,
    checkedAt: checkedAt,
    lastObservedAt: lastObservedAt,
    denialReason: denialReason,
    forceUpdateMessage: forceUpdateMessage,
  );
}

class LicenseVerification {
  const LicenseVerification({
    required this.valid,
    this.reason,
    this.shopId,
    this.licenseType,
    this.startsAt,
    this.expiresAt,
    this.graceDays,
    this.checkedAt,
    this.profile,
    this.forceUpdateMessage,
  });
  final bool valid;
  final String? reason;
  final String? shopId;
  final String? licenseType;
  final DateTime? startsAt;
  final DateTime? expiresAt;
  final int? graceDays;
  final DateTime? checkedAt;
  final BusinessProfile? profile;
  final String? forceUpdateMessage;

  factory LicenseVerification.fromJson(Map<String, dynamic> json) =>
      LicenseVerification(
        valid: json['valid'] as bool,
        reason: json['reason'] as String?,
        shopId: json['shopId'] as String?,
        licenseType: json['licenseType'] as String?,
        startsAt: json['startsAt'] == null
            ? null
            : DateTime.parse(json['startsAt'] as String),
        expiresAt: json['expiresAt'] == null
            ? null
            : DateTime.parse(json['expiresAt'] as String),
        graceDays: json['graceDays'] as int?,
        checkedAt: json['checkedAt'] == null
            ? null
            : DateTime.parse(json['checkedAt'] as String),
        profile: json['profile'] == null
            ? null
            : BusinessProfile.fromServer(
                json['profile'] as Map<String, dynamic>,
              ),
        forceUpdateMessage: json['forceUpdateMessage'] as String?,
      );
}

class LicenseState {
  const LicenseState({
    this.snapshot,
    this.online = false,
    this.checking = false,
    this.error,
    this.updateMessage,
  });
  final LicenseSnapshot? snapshot;
  final bool online;
  final bool checking;
  final String? error;
  final String? updateMessage;

  LicenseAccess accessAt(DateTime now) {
    final license = snapshot;
    if (license == null) return LicenseAccess.needsActivation;
    if (reasonAt(now) != null) return LicenseAccess.readOnly;
    if (online) return LicenseAccess.active;
    return LicenseAccess.offlineGrace;
  }

  String? reasonAt(DateTime now) {
    final license = snapshot;
    if (license == null) return null;
    if (license.denialReason != null) return license.denialReason;
    if (now.isBefore(
      license.lastObservedAt.subtract(const Duration(minutes: 2)),
    )) {
      return 'clock_changed';
    }
    if (now.isBefore(license.startsAt)) return 'not_started';
    if (license.expiresAt != null && !now.isBefore(license.expiresAt!)) {
      return 'expired';
    }
    if (!online &&
        now.isAfter(license.checkedAt.add(Duration(days: license.graceDays)))) {
      return 'offline_grace_ended';
    }
    return null;
  }

  bool canWriteAt(DateTime now) => switch (accessAt(now)) {
    LicenseAccess.active || LicenseAccess.offlineGrace => true,
    _ => false,
  };
}

abstract class ActivationStore {
  Future<LicenseSnapshot?> readSnapshot();
  Future<void> writeSnapshot(LicenseSnapshot snapshot);
  Future<String> getOrCreateDeviceId();
}

class SecureActivationStore implements ActivationStore {
  SecureActivationStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _snapshotKey = 'tentbook.activation.v1';
  static const _deviceKey = 'tentbook.device.v1';

  @override
  Future<LicenseSnapshot?> readSnapshot() async {
    final encoded = await _storage.read(key: _snapshotKey);
    if (encoded == null) return null;
    return LicenseSnapshot.fromJson(
      jsonDecode(encoded) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> writeSnapshot(LicenseSnapshot snapshot) =>
      _storage.write(key: _snapshotKey, value: jsonEncode(snapshot.toJson()));

  @override
  Future<String> getOrCreateDeviceId() async {
    final existing = await _storage.read(key: _deviceKey);
    if (existing != null && existing.length >= 8) return existing;
    final generated = const Uuid().v4();
    await _storage.write(key: _deviceKey, value: generated);
    return generated;
  }
}

abstract class LicenseGateway {
  Future<LicenseVerification> activate(
    String key,
    String phone,
    String deviceId,
  );
  Future<LicenseVerification> check(LicenseSnapshot snapshot);
  Future<BusinessProfile> updateProfile(
    LicenseSnapshot snapshot,
    BusinessProfile profile,
  );
}

class LicenseNetworkException implements Exception {}

class LicenseRequestException implements Exception {}

class HttpLicenseGateway implements LicenseGateway {
  HttpLicenseGateway({String? baseUrl})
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

  Future<Map<String, dynamic>> _body(
    String key,
    String phone,
    String deviceId,
  ) async => {
    'licenseKey': key,
    'phone': phone,
    'deviceId': deviceId,
    'platform': kIsWeb ? 'web' : 'android',
    'deviceLabel': kIsWeb ? 'Web browser' : 'Android device',
    'appVersion': (await PackageInfo.fromPlatform()).version,
  };

  Future<T> _request<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == null || status >= 500 || status == 429) {
        throw LicenseNetworkException();
      }
      throw LicenseRequestException();
    }
  }

  @override
  Future<LicenseVerification> activate(
    String key,
    String phone,
    String deviceId,
  ) => _request(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/licenses/activate',
      data: await _body(key, phone, deviceId),
    );
    return LicenseVerification.fromJson(response.data!);
  });

  @override
  Future<LicenseVerification> check(LicenseSnapshot snapshot) =>
      _request(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/licenses/check',
          data: await _body(
            snapshot.licenseKey,
            snapshot.phone,
            snapshot.deviceId,
          ),
        );
        return LicenseVerification.fromJson(response.data!);
      });

  @override
  Future<BusinessProfile> updateProfile(
    LicenseSnapshot snapshot,
    BusinessProfile profile,
  ) => _request(() async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/v1/app/profile',
      data: profile.toServerInput(),
      options: Options(
        headers: {
          'Authorization': 'License ${snapshot.licenseKey}',
          'X-Device-ID': snapshot.deviceId,
          if (StaffAuth.token != null) 'X-Staff-Token': StaffAuth.token,
        },
      ),
    );
    return BusinessProfile.fromServer(
      response.data!['profile'] as Map<String, dynamic>,
    );
  });
}

final activationStoreProvider = Provider<ActivationStore>(
  (ref) => SecureActivationStore(),
);
final licenseGatewayProvider = Provider<LicenseGateway>(
  (ref) => HttpLicenseGateway(),
);
final initialLicenseProvider = Provider<LicenseSnapshot?>((ref) => null);
final licenseClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
final licenseControllerProvider =
    NotifierProvider<LicenseController, LicenseState>(LicenseController.new);

class LicenseController extends Notifier<LicenseState> {
  bool _refreshing = false;

  @override
  LicenseState build() =>
      LicenseState(snapshot: ref.watch(initialLicenseProvider));

  DateTime _now() => ref.read(licenseClockProvider)().toUtc();

  LicenseSnapshot _snapshotFrom(
    LicenseVerification result,
    String key,
    String phone,
    String deviceId,
    DateTime now,
  ) {
    if (!result.valid ||
        result.shopId == null ||
        result.licenseType == null ||
        result.startsAt == null ||
        result.graceDays == null ||
        result.checkedAt == null) {
      throw LicenseRequestException();
    }
    return LicenseSnapshot(
      licenseKey: key,
      phone: phone,
      deviceId: deviceId,
      shopId: result.shopId!,
      licenseType: result.licenseType!,
      startsAt: result.startsAt!,
      expiresAt: result.expiresAt,
      graceDays: result.graceDays!,
      checkedAt: result.checkedAt!,
      lastObservedAt: now,
    );
  }

  Future<bool> activate(String key, String phone) async {
    state = LicenseState(snapshot: state.snapshot, checking: true);
    try {
      final deviceId = await ref
          .read(activationStoreProvider)
          .getOrCreateDeviceId();
      final result = await ref
          .read(licenseGatewayProvider)
          .activate(key, phone, deviceId);
      if (!result.valid) {
        state = LicenseState(
          snapshot: state.snapshot,
          error: result.reason ?? 'invalid_key',
          updateMessage: result.forceUpdateMessage,
        );
        return false;
      }
      final snapshot = _snapshotFrom(result, key, phone, deviceId, _now());
      await ref.read(activationStoreProvider).writeSnapshot(snapshot);
      if (result.profile != null) {
        await ref
            .read(profileRepositoryProvider)
            .seedFromServer(result.profile!);
      }
      state = LicenseState(snapshot: snapshot, online: true);
      await syncPendingProfile();
      final current = state.snapshot!;
      if (StaffAuth.role != 'staff') {
        await ref
            .read(syncControllerProvider.notifier)
            .run(
              shopId: current.shopId,
              key: current.licenseKey,
              deviceId: current.deviceId,
            );
      }
      return true;
    } on LicenseNetworkException {
      state = LicenseState(
        snapshot: state.snapshot,
        error: 'network_unavailable',
      );
      return false;
    } catch (_) {
      state = LicenseState(
        snapshot: state.snapshot,
        error: 'activation_failed',
      );
      return false;
    }
  }

  Future<void> refresh() async {
    final old = state.snapshot;
    if (old == null || _refreshing) return;
    _refreshing = true;
    state = LicenseState(snapshot: old, online: false, checking: true);
    try {
      var checked = old;
      var result = await ref.read(licenseGatewayProvider).check(checked);
      if (!result.valid && result.reason == 'phone_mismatch') {
        final localPhone =
            (await ref.read(profileRepositoryProvider).load(old.shopId))?.phone;
        if (localPhone != null && localPhone != old.phone) {
          final candidate = old.withPhone(localPhone);
          final retried = await ref
              .read(licenseGatewayProvider)
              .check(candidate);
          if (retried.valid) {
            checked = candidate;
            result = retried;
          }
        }
      }
      final now = _now();
      if (result.valid) {
        if (result.shopId != old.shopId) throw LicenseRequestException();
        final snapshot = _snapshotFrom(
          result,
          old.licenseKey,
          checked.phone,
          old.deviceId,
          now,
        );
        await ref.read(activationStoreProvider).writeSnapshot(snapshot);
        if (result.profile != null) {
          await ref
              .read(profileRepositoryProvider)
              .seedFromServer(result.profile!);
        }
        state = LicenseState(snapshot: snapshot, online: true);
        await syncPendingProfile();
        final current = state.snapshot!;
        if (StaffAuth.role != 'staff') {
          await ref
              .read(syncControllerProvider.notifier)
              .run(
                shopId: current.shopId,
                key: current.licenseKey,
                deviceId: current.deviceId,
              );
        }
      } else {
        final denied = LicenseSnapshot(
          licenseKey: old.licenseKey,
          phone: old.phone,
          deviceId: old.deviceId,
          shopId: old.shopId,
          licenseType: result.licenseType ?? old.licenseType,
          startsAt: result.startsAt ?? old.startsAt,
          expiresAt: result.expiresAt ?? old.expiresAt,
          graceDays: result.graceDays ?? old.graceDays,
          checkedAt: old.checkedAt,
          lastObservedAt: now,
          denialReason: result.reason ?? 'license_inactive',
          forceUpdateMessage: result.forceUpdateMessage,
        );
        await ref.read(activationStoreProvider).writeSnapshot(denied);
        state = LicenseState(
          snapshot: denied,
          error: denied.denialReason,
          updateMessage: denied.forceUpdateMessage,
        );
      }
    } on LicenseNetworkException {
      final now = _now();
      if (now.isAfter(old.lastObservedAt)) {
        final observed = old.observedAt(now);
        try {
          await ref.read(activationStoreProvider).writeSnapshot(observed);
          state = LicenseState(snapshot: observed);
        } catch (_) {
          state = LicenseState(snapshot: old, error: 'storage_unavailable');
        }
      } else {
        state = LicenseState(snapshot: old);
      }
    } catch (_) {
      state = LicenseState(snapshot: old, error: 'verification_failed');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> syncPendingProfile() async {
    final snapshot = state.snapshot;
    if (snapshot == null || !state.canWriteAt(_now())) return;
    final repository = ref.read(profileRepositoryProvider);
    final pending = await repository.pendingDraft(snapshot.shopId);
    if (pending == null) return;
    try {
      final updated = await ref
          .read(licenseGatewayProvider)
          .updateProfile(snapshot, pending.profile);
      await repository.markSynced(snapshot.shopId, pending.sequence);
      await repository.seedFromServer(updated);
      final newSnapshot = snapshot.withPhone(updated.phone);
      await ref.read(activationStoreProvider).writeSnapshot(newSnapshot);
      state = LicenseState(snapshot: newSnapshot, online: true);
    } on LicenseNetworkException {
      // Keep the durable local outbox entry for the next successful check.
    } catch (_) {
      state = LicenseState(
        snapshot: snapshot,
        online: state.online,
        error: 'profile_sync_failed',
      );
    }
  }

  void tick() {
    final current = state;
    state = LicenseState(
      snapshot: current.snapshot,
      online: current.online,
      checking: current.checking,
      error: current.error,
    );
  }
}
