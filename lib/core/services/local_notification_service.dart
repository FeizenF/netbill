import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Layanan notifikasi lokal untuk pengingat jatuh tempo tagihan di perangkat Android.
/// Tidak menggunakan push notification jarak jauh karena aplikasi berjalan lokal.
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'netbill_billing_reminders';
  static const String _channelName = 'Pengingat Tagihan NetBill';
  static const String _channelDesc =
      'Notifikasi pengingat tanggal jatuh tempo tagihan internet Anda.';

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();

      _initialized = true;
    } catch (e) {
      debugPrint('LocalNotificationService init skipped: $e');
    }
  }

  /// Menjadwalkan pengingat jatuh tempo lokal H-3 dan hari H pukul 09.00 WIB.
  Future<void> scheduleDueDateReminder({
    required int invoiceId,
    required String periodLabel,
    required String amountText,
    required DateTime dueDate,
  }) async {
    if (!_initialized) return;
    try {
      final now = tz.TZDateTime.now(tz.local);
      final reminderDays = [3, 0];

      for (final daysBefore in reminderDays) {
        final targetDate = dueDate.subtract(Duration(days: daysBefore));
        final scheduled = tz.TZDateTime(
          tz.local,
          targetDate.year,
          targetDate.month,
          targetDate.day,
          9,
          0,
        );

        if (!scheduled.isAfter(now)) continue;

        final notifId = invoiceId * 10 + daysBefore;
        final title = daysBefore == 0
            ? 'Tagihan $periodLabel jatuh tempo hari ini'
            : 'Pengingat jatuh tempo tagihan $periodLabel';
        final body = daysBefore == 0
            ? 'Tagihan sebesar $amountText jatuh tempo hari ini. Segera selesaikan pembayaran.'
            : 'Tagihan sebesar $amountText akan jatuh tempo dalam $daysBefore hari.';

        await _plugin.zonedSchedule(
          id: notifId,
          title: title,
          body: body,
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              _channelName,
              channelDescription: _channelDesc,
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Failed scheduling local reminder: $e');
    }
  }

  /// Membatalkan pengingat untuk tagihan yang sudah lunas atau dibatalkan.
  Future<void> cancelInvoiceReminders(int invoiceId) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: invoiceId * 10);
      await _plugin.cancel(id: invoiceId * 10 + 3);
    } catch (e) {
      debugPrint('Failed cancelling reminder: $e');
    }
  }
}
