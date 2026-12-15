import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/helpers/app_logger.dart';
import 'local_storage_service.dart';

/// Schedules daily local reminders so users don't lose their Daily Streak or
/// incur a missed-day penalty in the Monthly Rankings.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const int _dailyReminderId = 1001;
  static const String _channelId = 'daily_streak_reminder';
  static const String _channelName = 'Daily Streak & Quiz Reminder';
  static const String _channelDescription =
      'Reminds you before midnight to complete your daily quiz and keep your streak alive.';

  static const String _enabledKey = 'daily_reminder_enabled';
  static const String _hourKey = 'daily_reminder_hour';
  static const String _minuteKey = 'daily_reminder_minute';

  static const int defaultHour = 21; // 9:00 PM (3 hours before midnight)
  static const int defaultMinute = 0;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool isEnabled() {
    try {
      return LocalStorageService.instance.getBool(_enabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  int getReminderHour() {
    try {
      final raw = LocalStorageService.instance.getString(_hourKey);
      final parsed = raw == null ? null : int.tryParse(raw);
      if (parsed != null && parsed >= 0 && parsed <= 23) return parsed;
    } catch (_) {}
    return defaultHour;
  }

  int getReminderMinute() {
    try {
      final raw = LocalStorageService.instance.getString(_minuteKey);
      final parsed = raw == null ? null : int.tryParse(raw);
      if (parsed != null && parsed >= 0 && parsed <= 59) return parsed;
    } catch (_) {}
    return defaultMinute;
  }

  /// Initializes the local notification plugin and timezone data, then
  /// schedules the daily reminder if enabled.
  Future<void> init() async {
    if (_initialized || !isSupportedPlatform) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Manila'));

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(settings);
      _initialized = true;

      if (isEnabled()) {
        await scheduleDailyReminder();
      }
    } catch (e, st) {
      AppLogger.error(
        'Notifications',
        'Initialization failed',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<bool> requestPermissions() async {
    if (!isSupportedPlatform) return false;
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final androidGranted =
          await androidImpl?.requestNotificationsPermission();

      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final iosGranted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      return (androidGranted ?? true) && (iosGranted ?? true);
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      await LocalStorageService.instance.setBool(_enabledKey, enabled);
    } catch (_) {}

    if (!isSupportedPlatform) return;
    if (!_initialized) {
      await init();
    }
    if (enabled) {
      await requestPermissions();
      await scheduleDailyReminder();
    } else {
      await cancelDailyReminder();
    }
  }

  Future<void> setReminderTime(int hour, int minute) async {
    final safeHour = hour.clamp(0, 23);
    final safeMinute = minute.clamp(0, 59);
    try {
      await LocalStorageService.instance
          .setString(_hourKey, safeHour.toString());
      await LocalStorageService.instance
          .setString(_minuteKey, safeMinute.toString());
    } catch (_) {}

    if (isEnabled()) {
      await scheduleDailyReminder();
    }
  }

  Future<void> scheduleDailyReminder() async {
    if (!isSupportedPlatform || !_initialized) return;
    try {
      await _plugin.cancel(_dailyReminderId);

      final hour = getReminderHour();
      final minute = getReminderMinute();
      final next = nextReminderInstance(hour: hour, minute: minute);

      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      );
      const darwinDetails = DarwinNotificationDetails();
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      await _plugin.zonedSchedule(
        _dailyReminderId,
        'Keep your Daily Streak alive! 🔥',
        "Take today's Daily Quiz before midnight to grow your streak and avoid the missed-day penalty.",
        next,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      AppLogger.error(
        'Notifications',
        'Failed to schedule daily reminder',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> cancelDailyReminder() async {
    if (!isSupportedPlatform || !_initialized) return;
    try {
      await _plugin.cancel(_dailyReminderId);
    } catch (_) {}
  }

  /// Computes the next occurrence of [hour]:[minute] in the local timezone.
  static tz.TZDateTime nextReminderInstance({
    required int hour,
    required int minute,
    tz.TZDateTime? now,
  }) {
    final ref = now ?? tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, ref.year, ref.month, ref.day, hour, minute);
    if (!scheduled.isAfter(ref)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
