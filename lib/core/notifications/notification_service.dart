import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/app_settings.dart';
import '../../data/models/attendance_record.dart';
import '../time/app_time.dart';
import 'notification_schedule.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'attendance_reminders';
  static const String _channelName = 'Attendance reminders';
  static const String _channelDescription =
      'Time-in and clock-out reminders for the workday';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  tz.Location? _location;

  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    tzdata.initializeTimeZones();
    _location = tz.getLocation('Asia/Manila');
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );
    try {
      await _plugin.initialize(settings: settings);
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDescription,
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
        );
        await android.requestNotificationsPermission();
        await android.requestExactAlarmsPermission();
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  Future<void> sync({
    required AppSettings settings,
    AttendanceRecord? today,
    Set<DateTime> leaveDates = const <DateTime>{},
    DateTime? now,
  }) async {
    if (!_initialized) return;
    final location = _location;
    if (location == null) return;
    final reference = now ?? AppTime.now();
    final slots = NotificationSchedule.slots(
      now: reference,
      workStart: settings.workStart,
      workEnd: settings.workEnd,
      timeIn: today?.timeIn,
      timeOut: today?.timeOut,
      leaveDates: leaveDates,
    );
    final pending = tz.TZDateTime.now(location);
    try {
      try {
        await _plugin.cancelAllPendingNotifications();
      } catch (_) {
        await _plugin.cancelAll();
      }
      for (final slot in slots) {
        final scheduled = tz.TZDateTime(
          location,
          slot.at.year,
          slot.at.month,
          slot.at.day,
          slot.at.hour,
          slot.at.minute,
        );
        if (!scheduled.isAfter(pending)) continue;
        final isTimeIn = slot.kind == ReminderKind.timeIn;
        final title = isTimeIn ? 'Time in reminder' : 'Clock out reminder';
        final body = isTimeIn
            ? 'Your shift starts at ${settings.workStartLabel}. '
                  'Remember to time in.'
            : 'Still at work? Remember to time out before you leave.';
        try {
          await _plugin.zonedSchedule(
            id: slot.id,
            title: title,
            body: body,
            scheduledDate: scheduled,
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: slot.kind.name,
          );
        } catch (_) {
          await _plugin.zonedSchedule(
            id: slot.id,
            title: title,
            body: body,
            scheduledDate: scheduled,
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: slot.kind.name,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    if (!_initialized) return;
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (_) {
      try {
        await _plugin.cancelAll();
      } catch (_) {}
    }
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
    ),
    iOS: DarwinNotificationDetails(),
  );
}
