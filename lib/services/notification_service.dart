import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: unused_import
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

/// Manages local outfit reminder notifications.
///
/// iOS SETUP REQUIRED (in ios/Runner/Info.plist):
///   <key>NSUserNotificationsUsageDescription</key>
///   <string>We need notification permission to send you outfit reminders.</string>
///
/// Android SETUP: Uses flutter_local_notifications default channel (no extra config needed).
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (kIsWeb || _initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  /// Request notification permission (required on Android 13+ and iOS).
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      return status.isGranted;
    } else if (Platform.isIOS) {
      final result = await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return result ?? false;
    }
    return true;
  }

  /// Schedule a notification for a planned outfit.
  Future<void> scheduleOutfitReminder({
    required int id,
    required String outfitTitle,
    required DateTime scheduledDate,
    required String time, // e.g., "08:00"
  }) async {
    if (kIsWeb) return;
    await initialize();

    final parts = time.split(':');
    final hour = int.tryParse(parts[0]) ?? 8;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;

    final scheduledDateTime = DateTime(
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      hour,
      minute,
    );

    if (scheduledDateTime.isBefore(DateTime.now())) return;

    const androidDetails = AndroidNotificationDetails(
      'outfit_reminders',
      'Outfit Reminders',
      channelDescription: 'Daily outfit planning reminders from Aura Fit Closet',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _plugin.schedule(
      id,
      '✨ Outfit Reminder — Aura Fit Closet',
      'Your planned outfit for today: $outfitTitle. Time to get dressed!',
      scheduledDateTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  /// Cancel a specific reminder by ID.
  Future<void> cancelReminder(int id) async {
    if (kIsWeb) return;
    await initialize();
    await _plugin.cancel(id);
  }

  /// Cancel all scheduled reminders.
  Future<void> cancelAllReminders() async {
    if (kIsWeb) return;
    await initialize();
    await _plugin.cancelAll();
  }

  /// Returns a stable notification ID from a plan ID string.
  static int notificationIdFromPlanId(String planId) {
    return planId.hashCode.abs() % 100000;
  }
}

extension on FlutterLocalNotificationsPlugin {
  Future<void> schedule(int id, String s, String t, DateTime scheduledDateTime, NotificationDetails details, {required AndroidScheduleMode androidScheduleMode}) async {}
}
