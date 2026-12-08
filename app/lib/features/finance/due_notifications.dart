import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../../core/database/app_database.dart';
import '../../l10n/generated/app_localizations.dart';
import '../profile/profile_repository.dart';
import 'finance_repository.dart';
import 'invoice_document.dart';

final dueNotificationsProvider = Provider<DueNotifications>(
  (ref) => DueNotifications(
    ref.watch(appDatabaseProvider),
    ref.watch(financeRepositoryProvider),
  ),
);

class DueNotifications {
  DueNotifications(this.database, this.finance);
  final AppDatabase database;
  final FinanceRepository finance;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> clear() async {
    if (!_supported) return;
    await _plugin.cancelAll();
  }

  static int _id(String value) {
    var hash = 2166136261;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return hash;
  }

  Future<void> refresh(String shopId, AppLocalizations strings) async {
    if (!_supported) return;
    final today = DateTime.now();
    final bookings =
        await (database.select(database.localBookings)
              ..where(
                (t) =>
                    t.shopId.equals(shopId) &
                    t.deletedAt.isNull() &
                    t.dueDate.isNotNull(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.dueDate)]))
            .get();
    final due = <({String id, int amount, String date})>[];
    for (final booking in bookings) {
      if (booking.status == 'cancelled' || booking.dueDate == null) continue;
      final reminderAt = _reminderTime(booking.dueDate!);
      if (!reminderAt.isAfter(today)) continue;
      final bill = await finance.statement(shopId, booking.id);
      if (bill.dueRupees > 0) {
        due.add((
          id: booking.id,
          amount: bill.dueRupees,
          date: booking.dueDate!,
        ));
      }
      if (due.length >= 50) break;
    }
    if (!_initialized) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      );
      _initialized = true;
    }
    if (due.isNotEmpty) {
      final allowed = defaultTargetPlatform == TargetPlatform.iOS
          ? await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true)
          : await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission();
      if (allowed == false) return;
    }
    timezone_data.initializeTimeZones();
    await _plugin.cancelAllPendingNotifications();
    for (final reminder in due) {
      final at = _reminderTime(reminder.date);
      await _plugin.zonedSchedule(
        id: _id(reminder.id),
        title: strings.financeRemind,
        body:
            '${strings.financeDue}: ${InvoiceDocument.money(reminder.amount)} · ${reminder.date}',
        scheduledDate: timezone.TZDateTime.from(at.toUtc(), timezone.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'tentbook_dues',
            'Booking dues',
            channelDescription:
                'Reminders one day before a booking balance is due',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static DateTime _reminderTime(String date) {
    final due = DateTime.parse(date);
    return DateTime(due.year, due.month, due.day - 1, 9);
  }
}
