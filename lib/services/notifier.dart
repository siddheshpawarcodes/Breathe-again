import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../content/content.dart';
import '../data/app_state.dart';
import '../data/risk.dart';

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

  /// (Re)schedules everything: the next 14 daily reminders (each can carry a
  /// different line) and, when switched on, a heads-up shortly before the
  /// hours the user has learned are hardest for them.
  static Future<void> sync(AppState app, ContentLibrary lib) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final s = app.settings;
      if (s.remindersOn) await _scheduleDaily(app, lib);
      if (s.riskReminders) await _scheduleRisk(app);
    } catch (e) {
      debugPrint('scheduling failed: $e');
    }
  }

  static Future<void> _scheduleDaily(AppState app, ContentLibrary lib) async {
    final s = app.settings;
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
  }

  /// "This is often a hard hour for you" 10 minutes before each learned risky
  /// hour, for the next 14 days. If there is a plan for the usual trigger at
  /// that time it is included (unless discreet wording is on).
  static Future<void> _scheduleRisk(AppState app) async {
    final hours = app.riskHours;
    if (hours.isEmpty) return;
    final s = app.settings;
    final now = tz.TZDateTime.now(tz.local);
    var id = 2000;
    for (final h in hours) {
      final trig = RiskInsights.topTriggerNear(app.cravings, app.slips, h);
      final plan = trig == null ? null : app.profile?.plans[trig];
      final body = s.discreetNotifications || plan == null
          ? 'A quiet minute for you. Take a slow breath before the next hour.'
          : 'Often a harder time for you. Your plan: $plan';
      for (var d = 0; d < 14; d++) {
        final base = tz.TZDateTime(tz.local, now.year, now.month, now.day + d, h);
        final when = base.subtract(const Duration(minutes: 10));
        if (!when.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: id++,
          title: 'Breath Again',
          body: body,
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'risk_time',
              'Before a hard hour',
              channelDescription: 'A heads-up shortly before the times of day you find hardest',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              visibility: NotificationVisibility.private,
            ),
            iOS: DarwinNotificationDetails(presentAlert: true, presentSound: false, presentBadge: false),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }
}
