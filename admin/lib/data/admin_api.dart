import 'package:dio/dio.dart';

class AdminUser {
  const AdminUser({required this.id, required this.email, required this.role});
  final String id;
  final String email;
  final String role;
  bool get canCreateShop => role == 'super_admin';

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id'] as String,
    email: json['email'] as String,
    role: json['role'] as String,
  );
}

class Shop {
  const Shop({
    required this.id,
    required this.shopName,
    required this.ownerName,
    required this.phone,
    this.address,
    this.town,
    this.district,
    this.gstin,
    this.upiId,
    this.invoiceFooter,
    this.invoiceTerms,
    this.salesReferrer,
  });

  final String id;
  final String shopName;
  final String ownerName;
  final String phone;
  final String? address;
  final String? town;
  final String? district;
  final String? gstin;
  final String? upiId;
  final String? invoiceFooter;
  final String? invoiceTerms;
  final String? salesReferrer;

  factory Shop.fromJson(Map<String, dynamic> json) => Shop(
    id: json['id'] as String,
    shopName: json['shopName'] as String,
    ownerName: json['ownerName'] as String,
    phone: json['phone'] as String,
    address: json['address'] as String?,
    town: json['town'] as String?,
    district: json['district'] as String?,
    gstin: json['gstin'] as String?,
    upiId: json['upiId'] as String?,
    invoiceFooter: json['invoiceFooter'] as String?,
    invoiceTerms: json['invoiceTerms'] as String?,
    salesReferrer: json['salesReferrer'] as String?,
  );
}

class ShopPage {
  const ShopPage({
    required this.shops,
    required this.total,
    required this.page,
  });
  final List<Shop> shops;
  final int total;
  final int page;
}

class ShopNote {
  const ShopNote({
    required this.id,
    required this.note,
    required this.ticketStatus,
    required this.authorEmail,
    required this.createdAt,
  });
  final String id;
  final String note;
  final String ticketStatus;
  final String authorEmail;
  final DateTime createdAt;

  factory ShopNote.fromJson(Map<String, dynamic> json) => ShopNote(
    id: json['id'] as String,
    note: json['note'] as String,
    ticketStatus: json['ticketStatus'] as String,
    authorEmail: json['authorEmail'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

class SellerDevice {
  const SellerDevice({
    required this.id,
    required this.platform,
    this.deviceLabel,
    this.appVersion,
    required this.boundAt,
    this.lastCheckAt,
    this.unboundAt,
  });
  final String id;
  final String platform;
  final String? deviceLabel;
  final String? appVersion;
  final DateTime boundAt;
  final DateTime? lastCheckAt;
  final DateTime? unboundAt;
  bool get isBound => unboundAt == null;

  factory SellerDevice.fromJson(Map<String, dynamic> json) => SellerDevice(
    id: json['id'] as String,
    platform: json['platform'] as String,
    deviceLabel: json['deviceLabel'] as String?,
    appVersion: json['appVersion'] as String?,
    boundAt: DateTime.parse(json['boundAt'] as String),
    lastCheckAt: json['lastCheckAt'] == null
        ? null
        : DateTime.parse(json['lastCheckAt'] as String),
    unboundAt: json['unboundAt'] == null
        ? null
        : DateTime.parse(json['unboundAt'] as String),
  );
}

class SellerLicense {
  const SellerLicense({
    required this.id,
    required this.licenseType,
    required this.status,
    required this.startsAt,
    this.expiresAt,
    required this.graceDays,
    required this.devices,
  });
  final String id;
  final String licenseType;
  final String status;
  final DateTime startsAt;
  final DateTime? expiresAt;
  final int graceDays;
  final List<SellerDevice> devices;
  bool get isActive => status == 'active';

  factory SellerLicense.fromJson(Map<String, dynamic> json) => SellerLicense(
    id: json['id'] as String,
    licenseType: json['licenseType'] as String,
    status: json['status'] as String,
    startsAt: DateTime.parse(json['startsAt'] as String),
    expiresAt: json['expiresAt'] == null
        ? null
        : DateTime.parse(json['expiresAt'] as String),
    graceDays: json['graceDays'] as int,
    devices: (json['devices'] as List<dynamic>? ?? [])
        .map((item) => SellerDevice.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class IssuedLicense {
  const IssuedLicense(this.license, this.key);
  final SellerLicense license;
  final String key;
}

class SellerPayment {
  const SellerPayment({
    required this.id,
    required this.entryType,
    required this.amountRupees,
    this.mode,
    this.reference,
    this.note,
    required this.occurredAt,
    required this.recordedBy,
  });
  final String id;
  final String entryType;
  final int amountRupees;
  final String? mode;
  final String? reference;
  final String? note;
  final DateTime occurredAt;
  final String recordedBy;

  factory SellerPayment.fromJson(Map<String, dynamic> json) => SellerPayment(
    id: json['id'] as String,
    entryType: json['entryType'] as String,
    amountRupees: json['amountRupees'] as int,
    mode: json['mode'] as String?,
    reference: json['reference'] as String?,
    note: json['note'] as String?,
    occurredAt: DateTime.parse(json['occurredAt'] as String),
    recordedBy: json['recordedBy'] as String,
  );
}

class SellerLedger {
  const SellerLedger({
    required this.payments,
    required this.total,
    required this.page,
    required this.chargesRupees,
    required this.receiptsRupees,
    required this.refundsRupees,
    required this.balanceRupees,
  });
  final List<SellerPayment> payments;
  final int total;
  final int page;
  final int chargesRupees;
  final int receiptsRupees;
  final int refundsRupees;
  final int balanceRupees;

  factory SellerLedger.fromJson(Map<String, dynamic> json) {
    final balance = json['balance'] as Map<String, dynamic>;
    return SellerLedger(
      payments: (json['payments'] as List<dynamic>)
          .map((item) => SellerPayment.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: json['total'] as int,
      page: json['page'] as int,
      chargesRupees: int.parse(balance['chargesRupees'] as String),
      receiptsRupees: int.parse(balance['receiptsRupees'] as String),
      refundsRupees: int.parse(balance['refundsRupees'] as String),
      balanceRupees: int.parse(balance['balanceRupees'] as String),
    );
  }
}

abstract class AdminRepository {
  Future<AdminUser> login(String email, String password);
  Future<void> logout();
  Future<ShopPage> listShops({
    String query = '',
    String district = '',
    int page = 1,
  });
  Future<Shop> createShop(Map<String, dynamic> fields);
  Future<Shop> updateShop(String id, Map<String, dynamic> fields);
  Future<List<ShopNote>> listNotes(String shopId);
  Future<ShopNote> addNote(String shopId, String note, String ticketStatus);
  Future<List<SellerLicense>> listLicenses(String shopId);
  Future<IssuedLicense> issueLicense(
    String shopId,
    Map<String, dynamic> fields,
  );
  Future<void> renewLicense(
    String shopId,
    String licenseId,
    Map<String, dynamic> fields,
  );
  Future<void> revokeLicense(String shopId, String licenseId);
  Future<String> regenerateLicense(String shopId, String licenseId);
  Future<void> unbindDevice(String shopId, String licenseId, String deviceId);
  Future<SellerLedger> listPayments(String shopId, {int page = 1});
  Future<void> recordPayment(String shopId, Map<String, dynamic> fields);
}

class AdminApiException implements Exception {
  const AdminApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class HttpAdminRepository implements AdminRepository {
  HttpAdminRepository({String? baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl:
              baseUrl ??
              const String.fromEnvironment(
                'API_BASE_URL',
                defaultValue: 'http://localhost:3000',
              ),
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );

  final Dio _dio;
  String? _accessToken;
  String? _refreshToken;

  @override
  Future<AdminUser> login(String email, String password) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/v1/admin/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = response.data!;
      _accessToken = data['accessToken'] as String;
      _refreshToken = data['refreshToken'] as String;
      return AdminUser.fromJson(data['admin'] as Map<String, dynamic>);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const AdminApiException('Email or password is incorrect.');
      }
      throw _message(error);
    }
  }

  @override
  Future<void> logout() async {
    final token = _refreshToken;
    _accessToken = null;
    _refreshToken = null;
    if (token == null) return;
    try {
      await _dio.post<void>(
        '/v1/admin/auth/logout',
        data: {'refreshToken': token},
      );
    } on DioException {
      // The local session is already cleared. An expired token is harmless.
    }
  }

  Future<Response<Map<String, dynamic>>> _request(
    String method,
    String path, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    Future<Response<Map<String, dynamic>>> send() =>
        _dio.request<Map<String, dynamic>>(
          path,
          data: data,
          queryParameters: queryParameters,
          options: Options(
            method: method,
            headers: {'Authorization': 'Bearer $_accessToken'},
          ),
        );
    try {
      return await send();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 && _refreshToken != null) {
        try {
          final refresh = await _dio.post<Map<String, dynamic>>(
            '/v1/admin/auth/refresh',
            data: {'refreshToken': _refreshToken},
          );
          _accessToken = refresh.data!['accessToken'] as String;
          _refreshToken = refresh.data!['refreshToken'] as String;
          return await send();
        } on DioException catch (refreshError) {
          if (refreshError.response?.statusCode == 401) {
            _accessToken = null;
            _refreshToken = null;
            throw const AdminApiException(
              'Session expired. Sign out and sign in again.',
            );
          }
          throw _message(refreshError);
        }
      }
      throw _message(error);
    }
  }

  AdminApiException _message(DioException error) {
    final status = error.response?.statusCode;
    if (status == 403) {
      return const AdminApiException(
        'You do not have permission for this action.',
      );
    }
    if (status == 404) {
      return const AdminApiException('This customer account was not found.');
    }
    if (status == 400) {
      return const AdminApiException(
        'Check the entered details and try again.',
      );
    }
    if (status == 409) {
      final code = (error.response?.data as Map<String, dynamic>?)?['error'];
      return AdminApiException(switch (code) {
        'active_license_exists' =>
          'This customer already has an active license.',
        'license_revoked' => 'A revoked license cannot be renewed.',
        'refund_exceeds_receipts' =>
          'Refund exceeds receipts after earlier refunds.',
        'device_not_bound' => 'This device is already unbound.',
        _ => 'This action is no longer available. Refresh and try again.',
      });
    }
    if (status == 401) {
      return const AdminApiException(
        'Session expired. Sign out and sign in again.',
      );
    }
    return const AdminApiException('Could not reach the server. Try again.');
  }

  @override
  Future<ShopPage> listShops({
    String query = '',
    String district = '',
    int page = 1,
  }) async {
    final response = await _request(
      'GET',
      '/v1/admin/shops',
      queryParameters: {
        'q': query,
        'district': district,
        'page': page,
        'limit': 25,
      },
    );
    final data = response.data!;
    return ShopPage(
      shops: (data['shops'] as List<dynamic>)
          .map((item) => Shop.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: data['total'] as int,
      page: data['page'] as int,
    );
  }

  @override
  Future<Shop> createShop(Map<String, dynamic> fields) async {
    final response = await _request('POST', '/v1/admin/shops', data: fields);
    return Shop.fromJson(response.data!['shop'] as Map<String, dynamic>);
  }

  @override
  Future<Shop> updateShop(String id, Map<String, dynamic> fields) async {
    final response = await _request(
      'PATCH',
      '/v1/admin/shops/$id',
      data: fields,
    );
    return Shop.fromJson(response.data!['shop'] as Map<String, dynamic>);
  }

  @override
  Future<List<ShopNote>> listNotes(String shopId) async {
    final response = await _request('GET', '/v1/admin/shops/$shopId/notes');
    return (response.data!['notes'] as List<dynamic>)
        .map((item) => ShopNote.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ShopNote> addNote(
    String shopId,
    String note,
    String ticketStatus,
  ) async {
    final response = await _request(
      'POST',
      '/v1/admin/shops/$shopId/notes',
      data: {'note': note, 'ticketStatus': ticketStatus},
    );
    return ShopNote.fromJson(response.data!['note'] as Map<String, dynamic>);
  }

  @override
  Future<List<SellerLicense>> listLicenses(String shopId) async {
    final response = await _request('GET', '/v1/admin/shops/$shopId/licenses');
    return (response.data!['licenses'] as List<dynamic>)
        .map((item) => SellerLicense.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<IssuedLicense> issueLicense(
    String shopId,
    Map<String, dynamic> fields,
  ) async {
    final response = await _request(
      'POST',
      '/v1/admin/shops/$shopId/licenses',
      data: fields,
    );
    return IssuedLicense(
      SellerLicense.fromJson(response.data!['license'] as Map<String, dynamic>),
      response.data!['licenseKey'] as String,
    );
  }

  @override
  Future<void> renewLicense(
    String shopId,
    String licenseId,
    Map<String, dynamic> fields,
  ) async {
    await _request(
      'PATCH',
      '/v1/admin/shops/$shopId/licenses/$licenseId',
      data: fields,
    );
  }

  @override
  Future<void> revokeLicense(String shopId, String licenseId) async {
    await _request(
      'POST',
      '/v1/admin/shops/$shopId/licenses/$licenseId/revoke',
    );
  }

  @override
  Future<String> regenerateLicense(String shopId, String licenseId) async {
    final response = await _request(
      'POST',
      '/v1/admin/shops/$shopId/licenses/$licenseId/regenerate',
    );
    return response.data!['licenseKey'] as String;
  }

  @override
  Future<void> unbindDevice(
    String shopId,
    String licenseId,
    String deviceId,
  ) async {
    await _request(
      'POST',
      '/v1/admin/shops/$shopId/licenses/$licenseId/devices/$deviceId/unbind',
    );
  }

  @override
  Future<SellerLedger> listPayments(String shopId, {int page = 1}) async {
    final response = await _request(
      'GET',
      '/v1/admin/shops/$shopId/payments',
      queryParameters: {'page': page},
    );
    return SellerLedger.fromJson(response.data!);
  }

  @override
  Future<void> recordPayment(String shopId, Map<String, dynamic> fields) async {
    await _request('POST', '/v1/admin/shops/$shopId/payments', data: fields);
  }
}
