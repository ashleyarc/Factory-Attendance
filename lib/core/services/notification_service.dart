import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';



// ═════════════════════════════════════════════════════════════════════════════
// TOP-LEVEL BACKGROUND MESSAGE HANDLER
// Must be a top-level function (not a class member) for FCM to call it when
// the app is terminated or in the background.
// ═════════════════════════════════════════════════════════════════════════════

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialised by the time this is called.
  debugPrint('[FCM Background] ${message.notification?.title}: '
      '${message.notification?.body}');
}

// ═════════════════════════════════════════════════════════════════════════════
// NOTIFICATION CHANNEL IDs & NAMES
// ═════════════════════════════════════════════════════════════════════════════

class _Channels {
  static const String attendanceId   = 'attendance_channel';
  static const String attendanceName = 'Notifikasi Absensi';
  static const String attendanceDesc = 'Pengingat dan konfirmasi absensi harian';

  static const String reminderID   = 'reminder_channel';
  static const String reminderName = 'Pengingat Harian';
  static const String reminderDesc = 'Pengingat absensi masuk dan keluar';
}

// ═════════════════════════════════════════════════════════════════════════════
// NOTIFICATION SERVICE
// ═════════════════════════════════════════════════════════════════════════════

/// Singleton service that manages:
/// * Firebase Cloud Messaging (FCM) token lifecycle
/// * Foreground / background / terminated message handling
/// * Local push notifications via [flutter_local_notifications]
///
/// Initialise once in `main()` **after** `Firebase.initializeApp()`:
/// ```dart
/// await NotificationService.instance.init();
/// ```
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  bool _initialised = false;

  // ── Notification details (reused) ─────────────────────────────────────────

  static const AndroidNotificationDetails _androidAttendance =
      AndroidNotificationDetails(
    _Channels.attendanceId,
    _Channels.attendanceName,
    channelDescription: _Channels.attendanceDesc,
    importance:         Importance.high,
    priority:           Priority.high,
    icon:               '@mipmap/ic_launcher',
    color:              Color(0xFFFF6B35), // Safety Orange
    enableVibration:    true,
    playSound:          true,
  );

  static const AndroidNotificationDetails _androidReminder =
      AndroidNotificationDetails(
    _Channels.reminderID,
    _Channels.reminderName,
    channelDescription: _Channels.reminderDesc,
    importance:         Importance.defaultImportance,
    priority:           Priority.defaultPriority,
    icon:               '@mipmap/ic_launcher',
    color:              Color(0xFF0B1D3A), // Deep Navy
  );

  static const DarwinNotificationDetails _ios = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  static const NotificationDetails _attendanceDetails = NotificationDetails(
    android: _androidAttendance,
    iOS:     _ios,
  );

  static const NotificationDetails _reminderDetails = NotificationDetails(
    android: _androidReminder,
    iOS:     _ios,
  );

  // ── IDs (unique per notification type) ────────────────────────────────────

  static const int _idCheckInSuccess  = 1001;
  static const int _idCheckInFailed   = 1002;
  static const int _idCheckOutSuccess = 1003;
  static const int _idCheckOutFailed  = 1004;
  static const int _idMorningReminder = 2001;
  static const int _idEveningReminder = 2002;
  static const int _idAdminBroadcast  = 3001;

  // ═══════════════════════════════════════════════════════════════════════════
  // INIT
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> init() async {
    if (_initialised) return;

    // ── 1. Background handler ─────────────────────────────────────────────
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // ── 2. Request permissions ────────────────────────────────────────────
    if (!kIsWeb) {
      final settings = await _fcm.requestPermission(
        alert:       true,
        badge:       true,
        sound:       true,
        provisional: false,
      );
      debugPrint('[FCM] Permission: ${settings.authorizationStatus}');
    }

    // ── 3. iOS foreground presentation options ─────────────────────────────
    if (!kIsWeb && Platform.isIOS) {
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    // ── 4. Local notifications plugin ─────────────────────────────────────
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit     = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onLocalTap,
    );

    // Create Android notification channels explicitly (required Android 8+)
    if (!kIsWeb && Platform.isAndroid) {
      final plugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _Channels.attendanceId,
          _Channels.attendanceName,
          description: _Channels.attendanceDesc,
          importance:  Importance.high,
        ),
      );
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _Channels.reminderID,
          _Channels.reminderName,
          description: _Channels.reminderDesc,
          importance:  Importance.defaultImportance,
        ),
      );
    }

    // ── 5. FCM foreground listener ─────────────────────────────────────────
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);

    // ── 6. FCM tap handler (app in background, notification tapped) ────────
    FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpenedApp);

    // ── 7. Check if app was launched from a notification ───────────────────
    final initial = await _fcm.getInitialMessage();
    if (initial != null) _onMessageOpenedApp(initial);

    _initialised = true;
    debugPrint('[NotificationService] Initialised.');
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TOKEN MANAGEMENT
  // ═══════════════════════════════════════════════════════════════════════════

  /// Returns the current FCM device token. Store this in Firestore so
  /// Cloud Functions can send targeted push notifications.
  Future<String?> getToken() async {
    try {
      return await _fcm.getToken();
    } catch (e) {
      debugPrint('[FCM] Failed to get token: $e');
      return null;
    }
  }

  /// Subscribe this device to a named topic (e.g. `'all_employees'`).
  Future<void> subscribeToTopic(String topic) async {
    await _fcm.subscribeToTopic(topic);
  }

  /// Unsubscribe from a topic.
  Future<void> unsubscribeFromTopic(String topic) async {
    await _fcm.unsubscribeFromTopic(topic);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ATTENDANCE NOTIFICATIONS (triggered client-side)
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> showCheckInSuccess(String employeeName, String time) async {
    await _local.show(
      _idCheckInSuccess,
      '✅ Absen Masuk Berhasil',
      '$employeeName berhasil absen masuk pukul $time.',
      _attendanceDetails,
    );
  }

  Future<void> showCheckInFailed(String reason) async {
    await _local.show(
      _idCheckInFailed,
      '❌ Absen Masuk Gagal',
      reason,
      _attendanceDetails,
    );
  }

  Future<void> showCheckOutSuccess(String employeeName, String time,
      {int? workingMinutes}) async {
    final duration = workingMinutes != null
        ? ' (${workingMinutes ~/ 60}j ${workingMinutes % 60}m)'
        : '';
    await _local.show(
      _idCheckOutSuccess,
      '✅ Absen Keluar Berhasil',
      '$employeeName berhasil absen keluar pukul $time$duration.',
      _attendanceDetails,
    );
  }

  Future<void> showCheckOutFailed(String reason) async {
    await _local.show(
      _idCheckOutFailed,
      '❌ Absen Keluar Gagal',
      reason,
      _attendanceDetails,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // REMINDER NOTIFICATIONS
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> showMorningReminder() async {
    await _local.show(
      _idMorningReminder,
      '🏭 Pengingat Absen Masuk',
      'Jangan lupa absen masuk hari ini! Klik untuk membuka aplikasi.',
      _reminderDetails,
    );
  }

  Future<void> showEveningReminder() async {
    await _local.show(
      _idEveningReminder,
      '🏭 Pengingat Absen Keluar',
      'Jangan lupa absen keluar sebelum meninggalkan pabrik.',
      _reminderDetails,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ADMIN BROADCAST (sent server-side via FCM topic, displayed locally here)
  // ═══════════════════════════════════════════════════════════════════════════

  Future<void> showAdminBroadcast(String title, String body) async {
    await _local.show(
      _idAdminBroadcast,
      title,
      body,
      _attendanceDetails,
    );
  }

  /// Cancel all displayed notifications.
  Future<void> cancelAll() async {
    await _local.cancelAll();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PRIVATE HANDLERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Foreground FCM message → display as local notification.
  void _onForegroundMessage(RemoteMessage message) {
    debugPrint('[FCM Foreground] ${message.notification?.title}');
    final n = message.notification;
    if (n == null) return;

    _local.show(
      message.hashCode,
      n.title,
      n.body,
      _attendanceDetails,
    );
  }

  /// User tapped an FCM notification while app was backgrounded.
  void _onMessageOpenedApp(RemoteMessage message) {
    debugPrint('[FCM OpenedApp] ${message.data}');
    // Navigate based on data payload. Example:
    // if (message.data['route'] == '/attendance') { ... }
    // Wire this up to your AppRouter.navigatorKey in production.
  }

  /// User tapped a local notification.
  void _onLocalTap(NotificationResponse response) {
    debugPrint('[LocalNotification] payload: ${response.payload}');
    // Navigate based on response.payload. Wire to AppRouter.navigatorKey.
  }
}
