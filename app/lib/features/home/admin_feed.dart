import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../items/catalog_repository.dart';

class AppAnnouncement {
  const AppAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.startsAt,
    this.endsAt,
  });
  final String id;
  final String title;
  final String body;
  final DateTime startsAt;
  final DateTime? endsAt;

  factory AppAnnouncement.fromJson(Map<String, dynamic> value) =>
      AppAnnouncement(
        id: value['id'] as String,
        title: value['title'] as String,
        body: value['body'] as String,
        startsAt: DateTime.parse(value['startsAt'] as String),
        endsAt: value['endsAt'] == null
            ? null
            : DateTime.parse(value['endsAt'] as String),
      );

  bool activeAt(DateTime time) =>
      !startsAt.isAfter(time) && (endsAt == null || endsAt!.isAfter(time));
}

class AdminFeedState {
  const AdminFeedState({this.shopId, this.announcements = const []});
  final String? shopId;
  final List<AppAnnouncement> announcements;
}

final adminFeedProvider = NotifierProvider<AdminFeedController, AdminFeedState>(
  AdminFeedController.new,
);

class AdminFeedController extends Notifier<AdminFeedState> {
  bool _refreshing = false;
  Future<void>? _cacheLoading;

  @override
  AdminFeedState build() => const AdminFeedState();

  Future<void> loadCached(String shopId) async {
    if (state.shopId == shopId) {
      await _cacheLoading;
      return;
    }
    state = AdminFeedState(shopId: shopId);
    final loading = () async {
      try {
        final cache = await SharedPreferencesAsync().getString(
          'tentbook.announcements.$shopId',
        );
        if (cache == null) return;
        final values = (jsonDecode(cache) as List<dynamic>)
            .map(
              (value) =>
                  AppAnnouncement.fromJson(value as Map<String, dynamic>),
            )
            .where((item) => item.activeAt(DateTime.now().toUtc()))
            .toList();
        if (state.shopId == shopId) {
          state = AdminFeedState(shopId: shopId, announcements: values);
        }
      } catch (_) {
        // Announcements are optional. A corrupt cache must not block the app.
      }
    }();
    _cacheLoading = loading;
    await loading;
    if (identical(_cacheLoading, loading)) _cacheLoading = null;
  }

  Future<void> refresh({
    required String shopId,
    required String key,
    required String deviceId,
  }) async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await _cacheLoading;
      final dio = Dio(
        BaseOptions(
          baseUrl: const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://localhost:3000',
          ),
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      final response = await dio.get<Map<String, dynamic>>(
        '/v1/app/admin-feed',
        queryParameters: {'platform': kIsWeb ? 'web' : 'android'},
        options: Options(
          headers: {'Authorization': 'License $key', 'X-Device-ID': deviceId},
        ),
      );
      final data = response.data!;
      await ref
          .read(catalogRepositoryProvider)
          .applyMasterFeed(shopId, data['catalog'] as List<dynamic>);
      final raw = data['announcements'] as List<dynamic>;
      final announcements = raw
          .map(
            (value) => AppAnnouncement.fromJson(value as Map<String, dynamic>),
          )
          .toList();
      await SharedPreferencesAsync().setString(
        'tentbook.announcements.$shopId',
        jsonEncode(raw),
      );
      if (state.shopId == shopId) {
        state = AdminFeedState(shopId: shopId, announcements: announcements);
      }
    } catch (_) {
      // Core offline work remains available when this optional feed is offline.
    } finally {
      _refreshing = false;
    }
  }
}
