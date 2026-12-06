import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../onboarding/license_controller.dart';
import '../finance/due_notifications.dart';
import 'staff_auth.dart';
export 'staff_auth.dart';

class StaffMember {
  const StaffMember({
    required this.id,
    required this.name,
    required this.role,
    required this.isActive,
    this.phone,
    this.credentialVersion = 1,
  });
  final String id;
  final String name;
  final String role;
  final bool isActive;
  final String? phone;
  final int credentialVersion;

  factory StaffMember.fromJson(Map<String, dynamic> data) => StaffMember(
    id: data['id'] as String,
    name: data['name'] as String,
    role: data['role'] as String,
    isActive: data['isActive'] as bool,
    phone: data['phone'] as String?,
    credentialVersion: data['credentialVersion'] as int? ?? 1,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role,
    'isActive': isActive,
    'phone': phone,
    'credentialVersion': credentialVersion,
  };
}

class StaffState {
  const StaffState({
    this.loading = true,
    this.members = const [],
    this.current,
    this.error,
    this.shopId,
    this.verified = false,
  });
  final bool loading;
  final List<StaffMember> members;
  final StaffMember? current;
  final String? error;
  final String? shopId;
  final bool verified;
  bool get configured => members.isNotEmpty;
  bool get canManage => current?.role == 'owner' || current?.role == 'manager';
  bool get isStaff => current?.role == 'staff';
}

class StaffGateway {
  StaffGateway({String? baseUrl})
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

  Options _auth(LicenseSnapshot license) => Options(
    headers: {
      'Authorization': 'License ${license.licenseKey}',
      'X-Device-ID': license.deviceId,
      if (StaffAuth.token != null) 'X-Staff-Token': StaffAuth.token,
    },
  );

  Future<List<StaffMember>> list(LicenseSnapshot license) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/app/staff',
      options: _auth(license),
    );
    return (response.data!['staff'] as List)
        .map((row) => StaffMember.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> bootstrap(LicenseSnapshot license, String pin) async {
    await _dio.post(
      '/v1/app/staff/bootstrap',
      data: {'pin': pin},
      options: _auth(license),
    );
  }

  Future<(StaffMember, String)> login(
    LicenseSnapshot license,
    String staffId,
    String pin,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/app/staff/login',
      data: {'staffId': staffId, 'pin': pin},
      options: _auth(license),
    );
    return (
      StaffMember.fromJson(response.data!['staff'] as Map<String, dynamic>),
      response.data!['token'] as String,
    );
  }

  Future<StaffMember> create(
    LicenseSnapshot license,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/app/staff',
      data: data,
      options: _auth(license),
    );
    return StaffMember.fromJson(
      response.data!['staff'] as Map<String, dynamic>,
    );
  }

  Future<StaffMember> update(
    LicenseSnapshot license,
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/v1/app/staff/$id',
      data: data,
      options: _auth(license),
    );
    return StaffMember.fromJson(
      response.data!['staff'] as Map<String, dynamic>,
    );
  }

  Future<void> changePin(
    LicenseSnapshot license,
    String currentPin,
    String newPin,
  ) async {
    await _dio.patch<void>(
      '/v1/app/staff/me/pin',
      data: {'currentPin': currentPin, 'newPin': newPin},
      options: _auth(license),
    );
  }

  Future<void> assign(
    LicenseSnapshot license,
    String bookingId,
    String staffId,
    bool assigned,
  ) async {
    final path = '/v1/app/bookings/$bookingId/assignments/$staffId';
    if (assigned) {
      await _dio.put<void>(path, options: _auth(license));
    } else {
      await _dio.delete<void>(path, options: _auth(license));
    }
  }

  Future<List<Map<String, dynamic>>> assignments(
    LicenseSnapshot license,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/app/assignments',
      options: _auth(license),
    );
    return (response.data!['assignments'] as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> assigned(LicenseSnapshot license) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/app/staff/assigned',
      options: _auth(license),
    );
    return (response.data!['bookings'] as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> activity(LicenseSnapshot license) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/app/activity',
      options: _auth(license),
    );
    return (response.data!['activity'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> push(
    LicenseSnapshot license,
    Map<String, dynamic> change,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/sync/push',
      data: {
        'changes': [change],
      },
      options: _auth(license),
    );
    return (response.data!['results'] as List).first as Map<String, dynamic>;
  }
}

final staffGatewayProvider = Provider<StaffGateway>((ref) => StaffGateway());

abstract class StaffCache {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SecureStaffCache implements StaffCache {
  const SecureStaffCache();
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

final staffCacheProvider = Provider<StaffCache>(
  (ref) => const SecureStaffCache(),
);
final staffSessionProvider = NotifierProvider<StaffSession, StaffState>(
  StaffSession.new,
);

class StaffSession extends Notifier<StaffState> {
  String? _loadedShopId;
  @override
  StaffState build() => const StaffState();

  String _cacheKey(String shopId) => 'tentbook.staff.$shopId.v1';
  Future<Map<String, dynamic>> _read(String shopId) async {
    final value = await ref.read(staffCacheProvider).read(_cacheKey(shopId));
    return value == null ? {} : jsonDecode(value) as Map<String, dynamic>;
  }

  Future<void> _write(String shopId, Map<String, dynamic> data) =>
      ref.read(staffCacheProvider).write(_cacheKey(shopId), jsonEncode(data));

  String _verifier(String shopId, String staffId, String pin, String salt) {
    List<int> bytes = utf8.encode('$shopId:$staffId:$pin:$salt');
    for (var i = 0; i < 10000; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  Future<void> load(LicenseSnapshot license) async {
    if (_loadedShopId == license.shopId && !state.loading) return;
    _loadedShopId = license.shopId;
    StaffAuth.token = null;
    StaffAuth.role = null;
    state = StaffState(shopId: license.shopId);
    try {
      final cache = await _read(license.shopId);
      final members = ((cache['members'] as List?) ?? [])
          .map((row) => StaffMember.fromJson(row as Map<String, dynamic>))
          .toList();
      state = StaffState(
        loading: false,
        members: members,
        shopId: license.shopId,
        verified: cache.containsKey('members'),
      );
    } catch (_) {
      state = StaffState(loading: false, shopId: license.shopId);
    }
    await refresh(license);
  }

  Future<void> refresh(LicenseSnapshot license) async {
    try {
      final members = await ref.read(staffGatewayProvider).list(license);
      final current = state.current;
      final active = members
          .where(
            (m) =>
                m.id == current?.id &&
                m.isActive &&
                m.role == current?.role &&
                m.credentialVersion == current?.credentialVersion,
          )
          .firstOrNull;
      if (current != null && active == null) {
        StaffAuth.token = null;
        StaffAuth.role = null;
        try {
          await ref.read(dueNotificationsProvider).clear();
        } catch (_) {}
      }
      state = StaffState(
        loading: false,
        members: members,
        current: active,
        shopId: license.shopId,
        verified: true,
      );
      try {
        final cache = await _read(license.shopId);
        cache['members'] = members.map((m) => m.toJson()).toList();
        await _write(license.shopId, cache);
      } catch (_) {
        // Online sign in still works when local secure storage is unavailable.
      }
    } catch (_) {
      state = StaffState(
        loading: false,
        members: state.members,
        current: state.current,
        shopId: license.shopId,
        verified: state.verified,
      );
    }
  }

  Future<bool> login(
    LicenseSnapshot license,
    StaffMember member,
    String pin,
  ) async {
    if (!RegExp(r'^[0-9]{6,12}$').hasMatch(pin) || !member.isActive) {
      return false;
    }
    try {
      final result = await ref
          .read(staffGatewayProvider)
          .login(license, member.id, pin);
      StaffAuth.token = result.$2;
      StaffAuth.role = result.$1.role;
      if (result.$1.role == 'staff') {
        try {
          await ref.read(dueNotificationsProvider).clear();
        } catch (_) {}
      }
      state = StaffState(
        loading: false,
        members: state.members,
        current: result.$1,
        shopId: license.shopId,
        verified: true,
      );
      try {
        final cache = await _read(license.shopId);
        final verifiers = Map<String, dynamic>.from(
          (cache['verifiers'] as Map?) ?? {},
        );
        final random = Random.secure();
        final salt = List.generate(24, (_) => random.nextInt(256));
        final saltText = base64Encode(salt);
        verifiers[member.id] = {
          'salt': saltText,
          'hash': _verifier(license.shopId, member.id, pin, saltText),
          'version': result.$1.credentialVersion,
        };
        cache['verifiers'] = verifiers;
        await _write(license.shopId, cache);
      } catch (_) {
        // Online access is valid; offline PIN login needs secure storage.
      }
      return true;
    } on DioException catch (error) {
      if (error.response != null) return false;
      try {
        final cache = await _read(license.shopId);
        final verifier = (cache['verifiers'] as Map?)?[member.id] as Map?;
        if (verifier == null ||
            verifier['version'] != member.credentialVersion ||
            verifier['hash'] !=
                _verifier(
                  license.shopId,
                  member.id,
                  pin,
                  verifier['salt'] as String,
                )) {
          return false;
        }
        StaffAuth.token = null;
        StaffAuth.role = member.role;
        if (member.role == 'staff') {
          try {
            await ref.read(dueNotificationsProvider).clear();
          } catch (_) {}
        }
        state = StaffState(
          loading: false,
          members: state.members,
          current: member,
          shopId: license.shopId,
          verified: true,
        );
        return true;
      } catch (_) {
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  Future<bool> bootstrap(LicenseSnapshot license, String pin) async {
    try {
      await ref.read(staffGatewayProvider).bootstrap(license, pin);
      await refresh(license);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> pinChanged(LicenseSnapshot license) async {
    final current = state.current;
    if (current == null) return;
    final updated = [
      for (final member in state.members)
        member.id == current.id
            ? StaffMember(
                id: member.id,
                name: member.name,
                role: member.role,
                isActive: member.isActive,
                phone: member.phone,
                credentialVersion: member.credentialVersion + 1,
              )
            : member,
    ];
    StaffAuth.token = null;
    StaffAuth.role = null;
    try {
      await ref.read(dueNotificationsProvider).clear();
    } catch (_) {}
    state = StaffState(
      loading: false,
      members: updated,
      shopId: license.shopId,
      verified: true,
    );
    try {
      final cache = await _read(license.shopId);
      final verifiers = Map<String, dynamic>.from(
        (cache['verifiers'] as Map?) ?? {},
      );
      verifiers.remove(current.id);
      cache['verifiers'] = verifiers;
      cache['members'] = updated.map((member) => member.toJson()).toList();
      await _write(license.shopId, cache);
    } catch (_) {}
    await refresh(license);
  }

  void logout() {
    StaffAuth.token = null;
    StaffAuth.role = null;
    unawaited(
      ref.read(dueNotificationsProvider).clear().catchError((Object _) {}),
    );
    state = StaffState(
      loading: false,
      members: state.members,
      shopId: state.shopId,
      verified: state.verified,
    );
  }
}
