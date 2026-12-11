import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../content/content.dart';
import '../data/app_state.dart';

/// Local-only reminders. Notifications are scheduled ON the device by the OS;
/// no push service, token or server is involved.
class Notifier {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _discreet = [
    'A quiet minute for you. Tap to breathe.',
    'Your daily check-in is ready.',
    'Take a moment. You are doing well.',
    'Time for your daily session.',
  ];

  static Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('timezone init failed, using UTC: $e');
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('notification init failed: $e');
    }
  }

  static Future<bool> requestPermission() async {
    await init();
    if (!_ready) return false;
    try {
      if (Platform.isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        return await ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
      }
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? false;
      }
    } catch (e) {
      debugPrint('permission request failed: $e');
    }
    return false;
  }

  /// (Re)schedules the next 14 daily reminders so each can carry a different line.
  static Future<void> sync(AppState app, ContentLibrary lib) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final s = app.settings;
      if (!s.remindersOn) return;
      final now = tz.TZDateTime.now(tz.local);
      var first = tz.TZDateTime(tz.local, now.year, now.month, now.day, s.reminderHour, s.reminderMinute);
      if (!first.isAfter(now)) first = first.add(const Duration(days: 1));
      final pool = [...lib.affirmations, ...s.customAffirmations];
      for (var i = 0; i < 14; i++) {
        final when = tz.TZDateTime(tz.local, first.year, first.month, first.day + i, s.reminderHour, s.reminderMinute);
        final body = s.discreetNotifications || pool.isEmpty ? _discreet[i % _discreet.length] : pool[(when.day + when.month * 7 + i) % pool.length];
        await _plugin.zonedSchedule(
          id: 1000 + i,
          title: 'Breath Again',
          body: body,
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'daily_reminder',
              'Daily reminder',
              channelDescription: 'A gentle daily nudge for your session and check-in',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              visibility: NotificationVisibility.private,
            ),
            iOS: DarwinNotificationDetails(presentAlert: true, presentSound: false, presentBadge: false),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('scheduling failed: $e');
    }
  }
}
