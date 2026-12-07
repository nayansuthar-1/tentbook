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

class SellerDashboard {
  const SellerDashboard({
    required this.shops,
    required this.totalLicenses,
    required this.activeLicenses,
    required this.expiredLicenses,
    required this.activatedDevices,
    required this.recentlyActiveDevices,
    required this.openTickets,
    required this.balanceRupees,
    required this.districts,
    required this.recentShops,
  });
  final int shops;
  final int totalLicenses;
  final int activeLicenses;
  final int expiredLicenses;
  final int activatedDevices;
  final int recentlyActiveDevices;
  final int openTickets;
  final String balanceRupees;
  final List<Map<String, dynamic>> districts;
  final List<Map<String, dynamic>> recentShops;

  factory SellerDashboard.fromJson(Map<String, dynamic> json) =>
      SellerDashboard(
        shops: json['shops'] as int,
        totalLicenses: json['totalLicenses'] as int,
        activeLicenses: json['activeLicenses'] as int,
        expiredLicenses: json['expiredLicenses'] as int,
        activatedDevices: json['activatedDevices'] as int,
        recentlyActiveDevices: json['recentlyActiveDevices'] as int,
        openTickets: json['openTickets'] as int,
        balanceRupees: json['balanceRupees'] as String,
        districts: (json['districts'] as List<dynamic>)
            .cast<Map<String, dynamic>>(),
        recentShops: (json['recentShops'] as List<dynamic>)
            .cast<Map<String, dynamic>>(),
      );
}

class MasterCatalogItem {
  const MasterCatalogItem({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.defaultRateRupees,
    required this.defaultPricingMode,
    this.imagePath,
    required this.sortOrder,
    this.deletedAt,
  });
  final String id;
  final String name;
  final String category;
  final String unit;
  final int defaultRateRupees;
  final String defaultPricingMode;
  final String? imagePath;
  final int sortOrder;
  final DateTime? deletedAt;
  bool get archived => deletedAt != null;

  factory MasterCatalogItem.fromJson(Map<String, dynamic> json) =>
      MasterCatalogItem(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        unit: json['unit'] as String,
        defaultRateRupees: json['defaultRateRupees'] as int,
        defaultPricingMode: json['defaultPricingMode'] as String,
        imagePath: json['imagePath'] as String?,
        sortOrder: json['sortOrder'] as int,
        deletedAt: json['deletedAt'] == null
            ? null
            : DateTime.parse(json['deletedAt'] as String),
      );
}

class AppVersionRule {
  const AppVersionRule({
    required this.platform,
    required this.minimumVersion,
    required this.forceUpdateMessage,
  });
  final String platform;
  final String minimumVersion;
  final String forceUpdateMessage;

  factory AppVersionRule.fromJson(Map<String, dynamic> json) => AppVersionRule(
    platform: json['platform'] as String,
    minimumVersion: json['minimumVersion'] as String,
    forceUpdateMessage: json['forceUpdateMessage'] as String,
  );
}

class SellerAnnouncement {
  const SellerAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.startsAt,
    this.endsAt,
    required this.shopIds,
    this.deletedAt,
  });
  final String id;
  final String title;
  final String body;
  final DateTime startsAt;
  final DateTime? endsAt;
  final List<String> shopIds;
  final DateTime? deletedAt;

  factory SellerAnnouncement.fromJson(Map<String, dynamic> json) =>
      SellerAnnouncement(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        endsAt: json['endsAt'] == null
            ? null
            : DateTime.parse(json['endsAt'] as String),
        shopIds: (json['shopIds'] as List<dynamic>).cast<String>(),
        deletedAt: json['deletedAt'] == null
            ? null
            : DateTime.parse(json['deletedAt'] as String),
      );
}

class SupportTicket {
  const SupportTicket({
    required this.shopId,
    required this.shopName,
    required this.note,
    required this.status,
    required this.authorEmail,
    required this.createdAt,
    this.lastSyncAt,
    this.lastAppVersion,
    required this.bookingsCount,
  });
  final String shopId;
  final String shopName;
  final String note;
  final String status;
  final String authorEmail;
  final DateTime createdAt;
  final DateTime? lastSyncAt;
  final String? lastAppVersion;
  final int bookingsCount;

  factory SupportTicket.fromJson(Map<String, dynamic> json) => SupportTicket(
    shopId: json['shopId'] as String,
    shopName: json['shopName'] as String,
    note: json['note'] as String,
    status: json['status'] as String,
    authorEmail: json['authorEmail'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    lastSyncAt: json['lastSyncAt'] == null
        ? null
        : DateTime.parse(json['lastSyncAt'] as String),
    lastAppVersion: json['lastAppVersion'] as String?,
    bookingsCount: json['bookingsCount'] as int,
  );
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    required this.action,
    required this.targetType,
    required this.adminEmail,
    required this.occurredAt,
    this.shopName,
  });
  final String id;
  final String action;
  final String targetType;
  final String adminEmail;
  final String? shopName;
  final DateTime occurredAt;

  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) =>
      AdminAuditEntry(
        id: json['id'] as String,
        action: json['action'] as String,
        targetType: json['targetType'] as String,
        adminEmail: json['adminEmail'] as String,
        shopName: json['shopName'] as String?,
        occurredAt: DateTime.parse(json['occurredAt'] as String),
      );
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
  Future<SellerDashboard> dashboard() => throw UnimplementedError();
  Future<List<SupportTicket>> listTickets({String? status}) =>
      throw UnimplementedError();
  Future<List<MasterCatalogItem>> listCatalog() => throw UnimplementedError();
  Future<MasterCatalogItem> createCatalogItem(Map<String, dynamic> fields) =>
      throw UnimplementedError();
  Future<MasterCatalogItem> updateCatalogItem(
    String id,
    Map<String, dynamic> fields,
  ) => throw UnimplementedError();
  Future<void> setCatalogArchived(String id, {required bool archived}) =>
      throw UnimplementedError();
  Future<List<AppVersionRule>> listVersions() => throw UnimplementedError();
  Future<AppVersionRule> saveVersion(
    String platform,
    Map<String, dynamic> fields,
  ) => throw UnimplementedError();
  Future<List<SellerAnnouncement>> listAnnouncements() =>
      throw UnimplementedError();
  Future<SellerAnnouncement> saveAnnouncement(
    String? id,
    Map<String, dynamic> fields,
  ) => throw UnimplementedError();
  Future<void> archiveAnnouncement(String id) => throw UnimplementedError();
  Future<List<AdminAuditEntry>> listAudit({int page = 1}) =>
      throw UnimplementedError();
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

  @override
  Future<SellerDashboard> dashboard() async {
    final response = await _request('GET', '/v1/admin/dashboard');
    return SellerDashboard.fromJson(response.data!);
  }

  @override
  Future<List<SupportTicket>> listTickets({String? status}) async {
    final response = await _request(
      'GET',
      '/v1/admin/support/tickets',
      queryParameters: status == null ? null : {'status': status},
    );
    return (response.data!['tickets'] as List<dynamic>)
        .map((value) => SupportTicket.fromJson(value as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<MasterCatalogItem>> listCatalog() async {
    final response = await _request('GET', '/v1/admin/catalog');
    return (response.data!['items'] as List<dynamic>)
        .map(
          (value) => MasterCatalogItem.fromJson(value as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<MasterCatalogItem> createCatalogItem(
    Map<String, dynamic> fields,
  ) async {
    final response = await _request('POST', '/v1/admin/catalog', data: fields);
    return MasterCatalogItem.fromJson(
      response.data!['item'] as Map<String, dynamic>,
    );
  }

  @override
  Future<MasterCatalogItem> updateCatalogItem(
    String id,
    Map<String, dynamic> fields,
  ) async {
    final response = await _request(
      'PATCH',
      '/v1/admin/catalog/$id',
      data: fields,
    );
    return MasterCatalogItem.fromJson(
      response.data!['item'] as Map<String, dynamic>,
    );
  }

  @override
  Future<void> setCatalogArchived(String id, {required bool archived}) async {
    await _request(
      'POST',
      '/v1/admin/catalog/$id/${archived ? 'archive' : 'restore'}',
    );
  }

  @override
  Future<List<AppVersionRule>> listVersions() async {
    final response = await _request('GET', '/v1/admin/versions');
    return (response.data!['versions'] as List<dynamic>)
        .map((value) => AppVersionRule.fromJson(value as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<AppVersionRule> saveVersion(
    String platform,
    Map<String, dynamic> fields,
  ) async {
    final response = await _request(
      'PUT',
      '/v1/admin/versions/$platform',
      data: fields,
    );
    return AppVersionRule.fromJson(
      response.data!['version'] as Map<String, dynamic>,
    );
  }

  @override
  Future<List<SellerAnnouncement>> listAnnouncements() async {
    final response = await _request('GET', '/v1/admin/announcements');
    return (response.data!['announcements'] as List<dynamic>)
        .map(
          (value) => SellerAnnouncement.fromJson(value as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<SellerAnnouncement> saveAnnouncement(
    String? id,
    Map<String, dynamic> fields,
  ) async {
    final response = await _request(
      id == null ? 'POST' : 'PATCH',
      id == null ? '/v1/admin/announcements' : '/v1/admin/announcements/$id',
      data: fields,
    );
    return SellerAnnouncement.fromJson(
      response.data!['announcement'] as Map<String, dynamic>,
    );
  }

  @override
  Future<void> archiveAnnouncement(String id) async {
    await _request('POST', '/v1/admin/announcements/$id/archive');
  }

  @override
  Future<List<AdminAuditEntry>> listAudit({int page = 1}) async {
    final response = await _request(
      'GET',
      '/v1/admin/audit',
      queryParameters: {'page': page},
    );
    return (response.data!['entries'] as List<dynamic>)
        .map((value) => AdminAuditEntry.fromJson(value as Map<String, dynamic>))
        .toList();
  }
}
