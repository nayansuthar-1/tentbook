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
}
