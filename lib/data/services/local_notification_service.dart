// lib/data/services/local_notification_service.dart
//
// Generic local-notification infrastructure. A thin singleton around
// `flutter_local_notifications` with timezone-aware scheduling, exact /
// inexact alarm fallback and a headless permission request. No business
// specifics — add your own channels / payloads on top.
//
// Android requirements (already wired in the template):
//   - `@drawable/ic_notification` small icon (res/drawable/ic_notification.xml)
//   - `android.enableResourceOptimizations=false` in gradle.properties — AGP's
//     release resource optimization strips names referenced only by string
//     at runtime (the small icon, raw sounds) → `invalid_icon` in RELEASE only.
//   - ScheduledNotificationReceiver / BootReceiver in AndroidManifest.xml.
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/shared/utils/crash_reporter.dart';
import '../../core/shared/utils/logger_helper.dart';
import 'phone_time_zone.dart';

/// Shows and schedules local notifications. Use the [instance]; call
/// [initialize] once before anything else.
class LocalNotificationService {
  LocalNotificationService._internal();

  static final LocalNotificationService instance =
      LocalNotificationService._internal();

  /// Android drawable for the notification small icon. Android silhouettes
  /// it (only alpha survives).
  static const String _smallIconResource = '@drawable/ic_notification';

  /// Full-color large icon shown in the expanded notification body.
  static const AndroidBitmap<Object> _largeIcon = DrawableResourceAndroidBitmap(
    '@mipmap/ic_launcher',
  );

  /// Default Android channel — FCM foreground pushes are mirrored here too
  /// (see `default_notification_channel_id` in AndroidManifest.xml).
  static const String defaultChannelId = 'default_channel';

  /// How the default channel is labelled in Android's notification
  /// settings.
  static const String defaultChannelName = 'General';
  static const String defaultChannelDescription = 'General app notifications';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  final Random _random = Random();

  /// The phone's time zone, loaded for the first notification scheduled:
  /// the start of the app needs none of it, and nothing about it may keep
  /// the notifications that need no zone from working.
  Future<void>? _timeZone;

  bool get isInitialized => _initialized;

  /// Initializes the plugin and the default channel. Does NOT
  /// request OS permission — call [requestPermission] at a moment that gives
  /// the prompt context. Safe to call multiple times.
  ///
  /// [onTap] fires when the user taps a notification while the app is alive
  /// (foreground / background warm start). Cold-start taps (app terminated)
  /// don't go through it — read [getLaunchPayload] instead. Injected from the
  /// app layer so this service doesn't depend on the router.
  Future<void> initialize({void Function(String? payload)? onTap}) async {
    if (_initialized) return;

    try {
      const androidSettings = AndroidInitializationSettings(_smallIconResource);
      // Explicit `false` — the plugin's default requests all three at
      // `initialize()` time, which would fire the OS permission dialog at
      // boot with no context.
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) =>
            onTap?.call(response.payload),
      );

      // Pre-create channels. The plugin auto-creates from
      // AndroidNotificationDetails on first `show`, but scheduled
      // notifications can race: the OS fires before the channel exists →
      // silent drop.
      await ensureChannel(
        const AndroidNotificationChannel(
          defaultChannelId,
          defaultChannelName,
          description: defaultChannelDescription,
          importance: Importance.high,
        ),
      );

      _initialized = true;
    } on Object catch (e, stack) {
      // Never let a notification-init failure block app boot. initialize()
      // runs pre-runApp(), so an uncaught throw here prevents the first
      // frame and hangs the splash forever. Log + report and leave
      // `_initialized = false` so a later call can retry.
      logger.e(
        '[Notif] initialize failed — notifications disabled this session',
        error: e,
        stackTrace: stack,
      );
      reportNonFatal(
        e,
        stack,
        reason: 'LocalNotificationService.initialize failed',
      );
    }
  }

  /// Creates (or updates) an Android channel. Sound is bound at channel
  /// creation and CANNOT be changed later — use a new channel id instead.
  /// No-op on iOS.
  Future<void> ensureChannel(AndroidNotificationChannel channel) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(channel);
  }

  /// Requests OS notification permission (Android 13+ runtime prompt / iOS
  /// alert-badge-sound). Returns whether it is granted.
  Future<bool> requestPermission() async {
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    } on Object catch (e, st) {
      logger.e('[Notif] requestPermission failed', error: e, stackTrace: st);
      return false;
    }
  }

  NotificationDetails _details({
    String channelId = defaultChannelId,
    String channelName = defaultChannelName,
    String channelDescription = defaultChannelDescription,
  }) {
    final android = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIconResource,
      largeIcon: _largeIcon,
    );
    const darwin = DarwinNotificationDetails();
    return NotificationDetails(android: android, iOS: darwin);
  }

  /// Shows an immediate notification. Returns the notification id used.
  Future<int> showNotification({
    required String title,
    required String body,
    int? id,
    String? payload,
    String channelId = defaultChannelId,
    String channelName = defaultChannelName,
    String channelDescription = defaultChannelDescription,
  }) async {
    final notificationId = id ?? generateId();
    await _plugin.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: _details(
        channelId: channelId,
        channelName: channelName,
        channelDescription: channelDescription,
      ),
      payload: payload,
    );
    return notificationId;
  }

  /// Schedules a notification at [scheduledDate] (timezone-aware).
  /// Returns the notification id used. Past dates are skipped.
  Future<int> scheduleNotification({
    required String title,
    required String body,
    required DateTime scheduledDate,
    int? id,
    String? payload,
    String channelId = defaultChannelId,
    String channelName = defaultChannelName,
    String channelDescription = defaultChannelDescription,
  }) async {
    final notificationId = id ?? generateId();
    await (_timeZone ??= loadPhoneTimeZone());
    final tzDate = tz.TZDateTime.from(scheduledDate, tz.local);

    if (tzDate.isBefore(tz.TZDateTime.now(tz.local))) {
      debugPrint(
        '[Notif] schedule SKIP — id=$notificationId in past ($tzDate)',
      );
      return notificationId;
    }

    // Mode picked from the exact-alarm permission:
    //  - Granted → `alarmClock`: fires exactly even in deep doze (shows an
    //    alarm icon in the status bar).
    //  - Denied → `inexactAllowWhileIdle`: OS batches, may drift ±5-15 min.
    // Exact-alarm is Android-only — iOS ignores `androidScheduleMode`.
    final exact =
        Platform.isAndroid && await Permission.scheduleExactAlarm.isGranted;
    final mode = exact
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.inexactAllowWhileIdle;
    try {
      await _plugin.zonedSchedule(
        id: notificationId,
        title: title,
        body: body,
        scheduledDate: tzDate,
        notificationDetails: _details(
          channelId: channelId,
          channelName: channelName,
          channelDescription: channelDescription,
        ),
        androidScheduleMode: mode,
        payload: payload,
      );
      debugPrint(
        '[Notif] schedule OK — id=$notificationId fires at $tzDate '
        'mode=${exact ? "exact" : "inexact"}',
      );
    } on Exception catch (e, st) {
      // Android: SecurityException when SCHEDULE_EXACT_ALARM is denied.
      logger.e(
        '[Notif] schedule FAIL — id=$notificationId',
        error: e,
        stackTrace: st,
      );
      reportNonFatal(
        e,
        st,
        reason: 'Schedule notification failed: id=$notificationId',
      );
    }
    return notificationId;
  }

  /// Currently-pending (scheduled, not yet fired) notifications.
  Future<List<PendingNotificationRequest>> pendingRequests() {
    return _plugin.pendingNotificationRequests();
  }

  /// Cancels a single scheduled / shown notification by id.
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  /// Cancels every scheduled / shown notification.
  Future<void> cancelAll() => _plugin.cancelAll();

  /// Payload of the notification that LAUNCHED the app from a terminated
  /// state (cold-start tap), or `null`. Call once at boot and stash it for
  /// the first screen to consume.
  Future<String?> getLaunchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) {
      return null;
    }
    return details.notificationResponse?.payload;
  }

  /// Generates a collision-resistant 31-bit notification id.
  int generateId() => _random.nextInt(1 << 31);
}
