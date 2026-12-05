import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../database/models/subject.dart';
import '../database/models/timetable_slot.dart';

/// Local notification engine for weekly class timetable reminders & alerts
/// across Android (`POST_NOTIFICATIONS`) and iOS (`UNUserNotificationCenter`).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'class_snap_lectures';
  static const String _channelName = 'Lecture Reminders';
  static const String _channelDesc =
      'Reminds you 5 minutes before scheduled classes so you can snap slides.';
  static const String _remindersEnabledKey =
      'class_snap_lecture_reminders_enabled';

  static const int _timetableIdBase = 1000;
  static const int _maxTimetableNotifications = 50;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const _prefs = FlutterSecureStorage();

  bool _initialized = false;
  bool _webRemindersEnabled = true;

  bool get _isWidgetTest {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  bool get _isMobileNative =>
      !kIsWeb && !_isWidgetTest && (Platform.isAndroid || Platform.isIOS);

  Future<void> initialize() async {
    if (_initialized || !_isMobileNative) return;
    _initLocalTimezone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Delay iOS system alert until user taps Allow in Permissions / Timetable.
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      ),
    );

    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
        ),
      );
    }

    _initialized = true;
  }

  void _initLocalTimezone() {
    tz_data.initializeTimeZones();
    final now = DateTime.now();
    final targetOffsetMs = now.timeZoneOffset.inMilliseconds;

    tz.Location? matched;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset.inMilliseconds == targetOffsetMs) {
        matched = loc;
        break;
      }
    }
    tz.setLocalLocation(matched ?? tz.UTC);
  }

  Future<bool> requestOsPermission() async {
    if (!_isMobileNative) return true;
    await initialize();

    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await androidPlugin?.requestNotificationsPermission()) ?? false;
    }
    if (Platform.isIOS) {
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return (await iosPlugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          )) ??
          false;
    }
    return false;
  }

  Future<bool> areRemindersEnabled() async {
    if (!_isMobileNative) return _webRemindersEnabled;
    try {
      final raw = await _prefs.read(key: _remindersEnabledKey);
      if (raw == null) return true;
      return raw == 'true';
    } catch (_) {
      return true;
    }
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    if (!_isMobileNative) {
      _webRemindersEnabled = enabled;
      return;
    }
    try {
      await _prefs.write(
        key: _remindersEnabledKey,
        value: enabled ? 'true' : 'false',
      );
    } catch (_) {}
    if (!enabled) {
      await _cancelTimetableNotifications();
    }
  }

  NotificationDetails _buildDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
      ),
    );
  }

  /// Schedules weekly repeating notifications 5 minutes prior to each class slot.
  Future<void> syncTimetableReminders({
    required List<TimetableSlot> slots,
    required List<Subject> subjects,
  }) async {
    if (!_isMobileNative) return;
    await initialize();
    await _cancelTimetableNotifications();

    if (!await areRemindersEnabled() || slots.isEmpty) return;

    final subjectMap = <int, Subject>{
      for (final s in subjects)
        if (s.id != null) s.id!: s,
    };

    final limited = slots.take(_maxTimetableNotifications).toList();
    for (var i = 0; i < limited.length; i++) {
      final slot = limited[i];
      final subjectName =
          subjectMap[slot.subjectId]?.name ?? 'Lecture #${slot.subjectId}';
      final scheduled = _nextWeeklyInstance(
        dayOfWeek: slot.dayOfWeek,
        minuteOfDay: (slot.startMinutes - 5).clamp(0, 1439),
      );

      try {
        await _plugin.zonedSchedule(
          id: _timetableIdBase + i,
          scheduledDate: scheduled,
          notificationDetails: _buildDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          title: '$subjectName starts in 5 min',
          body:
              'Class window ${slot.timeRangeLabel}. Open Class Snap to auto-file slide photos.',
          payload: 'timetable:${slot.subjectId}',
        );
      } catch (_) {
        // Ignore OS scheduling restrictions when permission is withheld.
      }
    }
  }

  Future<void> _cancelTimetableNotifications() async {
    if (!_isMobileNative) return;
    for (var i = 0; i < _maxTimetableNotifications; i++) {
      try {
        await _plugin.cancel(id: _timetableIdBase + i);
      } catch (_) {}
    }
  }

  /// Sends an immediate confirmation notification so users can verify OS alerts.
  Future<void> sendTestReminder() async {
    if (!_isMobileNative) return;
    await initialize();
    await _plugin.show(
      id: 9001,
      title: 'Class Snap Alerts Active',
      body: 'Weekly lecture reminders & voice/capture notifications are ready.',
      notificationDetails: _buildDetails(),
      payload: 'test',
    );
  }

  static tz.TZDateTime _nextWeeklyInstance({
    required int dayOfWeek,
    required int minuteOfDay,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    final hour = minuteOfDay ~/ 60;
    final minute = minuteOfDay % 60;
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);

    while (scheduled.weekday != dayOfWeek || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
