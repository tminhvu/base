// lib/data/services/fcm_service.dart
//
// Firebase Cloud Messaging wrapper (both platforms).
//
// Lifecycle — split in 2 phases so the caller can choose block vs
// fire-and-forget:
//   Phase 1: [requestPermissionIfNeeded] — OS permission prompt (iOS, and
//     Android 13+). Instant when the status is already determined; blocks
//     only while the dialog is up. NOT called at boot — call it from the
//     screen where the prompt makes sense (deferred ask).
//   Phase 2: [completeInit] — background handler + listeners + token +
//     `getInitialMessage`. Must run EVERY launch (listeners re-attach after
//     each cold start). Called from `initializeServices()`; safe
//     fire-and-forget because the plugin queues messages natively until the
//     Dart listener subscribes. Independent of the permission status —
//     tokens mint and data-only pushes deliver regardless.
//
// Foreground display:
//   - iOS: presentation options below let the OS show the banner.
//   - Android: FCM never displays while foregrounded → mirrored to a local
//     notification on the default channel.
//
// APNs (iOS): the token resolves async after
// `didRegisterForRemoteNotificationsWithDeviceToken`; the plugin's method
// swizzling forwards it to FCM — no AppDelegate changes. Before APNs binds,
// `getToken()` THROWS `[apns-token-not-set]`, so it is skipped and
// `onTokenRefresh` delivers the token later.
//
// Idempotency: both phases guard with a done-flag + pending-future. The done
// flag is set ONLY when the body completes, so a throw mid-way stays
// retry-able on the next call.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../core/exceptions/failure_logger.dart';
import '../../core/shared/utils/crash_reporter.dart';
import '../../core/shared/utils/logger_helper.dart';
import 'local_notification_service.dart';

/// Top-level background handler — must be top-level (or static) and
/// annotated `@pragma('vm:entry-point')`: background pushes run in a
/// separate isolate that shares nothing with the main one (no Firebase, no
/// GetIt, no logger state) until re-initialized here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    // Separate isolate → re-init before any `.instance` access. Idempotent.
    await Firebase.initializeApp();

    debugPrint(
      '[FCM bg] messageId=${message.messageId} '
      'data=${message.data} notification=${message.notification?.title}',
    );

    // TODO(fcm): structured background work goes here (e.g. persist
    // `message.data` to drift / prefs for the main isolate to pick up).
    // Wrap each block in its own try so one failure doesn't skip reporting.
  } on Object catch (e, s) {
    reportBackgroundIsolateError('FCM background handler', e, s);
  }
}

typedef FcmMessageHandler = void Function(RemoteMessage message);
typedef FcmTokenHandler = Future<void> Function(String token);

/// Registered as a lazy singleton in DI; [completeInit] runs from
/// `initializeServices()` once Firebase is ready.
class FcmService {
  FcmService({required LocalNotificationService notificationService})
    : _notificationService = notificationService;

  final LocalNotificationService _notificationService;

  /// Process-global one-shot guard for [FirebaseMessaging.onBackgroundMessage]
  /// (per-PROCESS, can't be undone). Static so it survives [dispose].
  static bool _bgHandlerRegistered = false;

  bool _permissionRequested = false;
  bool _completed = false;
  Future<void>? _pendingPermission;
  Future<void>? _pendingComplete;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;
  StreamSubscription<String>? _onTokenRefreshSub;

  FcmMessageHandler? _onMessageTap;
  RemoteMessage? _pendingTap;

  /// Single sink for every FCM token (initial fetch + refresh). Wire the
  /// backend device-registration call here.
  FcmTokenHandler? onToken;

  /// Called when the user taps a push (warm or cold start). A cold-start tap
  /// that arrives before a handler is set is held and delivered as soon as
  /// one is assigned — so the router can wire this after the first frame.
  FcmMessageHandler? get onMessageTap => _onMessageTap;

  set onMessageTap(FcmMessageHandler? handler) {
    _onMessageTap = handler;
    final pending = _pendingTap;
    if (handler != null && pending != null) {
      _pendingTap = null;
      handler(pending);
    }
  }

  /// Phase 1 + 2 in sequence, for callers that don't need the split.
  Future<void> init() async {
    await requestPermissionIfNeeded();
    await completeInit();
  }

  /// Phase 1 — request notification permission. Idempotent per session.
  Future<void> requestPermissionIfNeeded() async {
    if (_permissionRequested) return;
    final pending = _pendingPermission;
    if (pending != null) return pending;
    final future = _runRequestPermission();
    _pendingPermission = future;
    try {
      await future;
    } finally {
      _pendingPermission = null;
    }
  }

  Future<void> _runRequestPermission() async {
    // Defaults: alert + badge + sound, `provisional: false` → explicit
    // dialog. Declined → still gets a token, but no alerts are delivered.
    final settings = await FirebaseMessaging.instance.requestPermission();
    logger.i('[FCM] permission status=${settings.authorizationStatus.name}');
    _permissionRequested = true;
  }

  /// Phase 2 — listeners, token, cold-start tap. Idempotent per session.
  Future<void> completeInit() async {
    if (_completed) return;
    final pending = _pendingComplete;
    if (pending != null) return pending;
    final future = _runCompleteInit();
    _pendingComplete = future;
    try {
      await future;
    } finally {
      _pendingComplete = null;
    }
  }

  Future<void> _runCompleteInit() async {
    final messaging = FirebaseMessaging.instance;

    if (!_bgHandlerRegistered) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      _bgHandlerRegistered = true;
    }

    // iOS: let the OS render pushes that carry a `notification` block while
    // the app is foregrounded. No-op on Android.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    await _fetchToken(messaging);

    _onTokenRefreshSub = messaging.onTokenRefresh.listen(
      _onTokenResolved,
      onError: (Object e, StackTrace s) =>
          _reportError('[FCM] onTokenRefresh error', e, s),
    );

    _onMessageSub = FirebaseMessaging.onMessage.listen(
      _onForegroundMessage,
      onError: (Object e, StackTrace s) =>
          _reportError('[FCM] onMessage error', e, s),
    );

    // Tap while the app was in background (suspended, not terminated).
    _onMessageOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen(
      (message) {
        logger.i(
          '[FCM tap-bg] messageId=${message.messageId} data=${message.data}',
        );
        _deliverTap(message);
      },
      onError: (Object e, StackTrace s) =>
          _reportError('[FCM] onMessageOpenedApp error', e, s),
    );

    // Tap while the app was terminated — consumed once per launch.
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      logger.i(
        '[FCM tap-cold] messageId=${initialMessage.messageId} '
        'data=${initialMessage.data}',
      );
      _deliverTap(initialMessage);
    }

    // Set LAST — only when the whole body ran without throwing.
    _completed = true;
  }

  Future<void> _fetchToken(FirebaseMessaging messaging) async {
    try {
      if (Platform.isIOS) {
        // APNs registration cold-start cost ~1-3s. Until it binds,
        // getToken() throws — skip and let onTokenRefresh deliver.
        final apnsToken = await messaging.getAPNSToken();
        logger.i('[FCM] APNs token=${_mask(apnsToken)}');
        if (apnsToken == null) return;
      }
      _onTokenResolved(await messaging.getToken());
    } on Object catch (e, s) {
      _reportError('[FCM] getToken failed', e, s);
    }
  }

  void _onForegroundMessage(RemoteMessage message) {
    logger.i(
      '[FCM fg] messageId=${message.messageId} '
      'data=${message.data} title=${message.notification?.title}',
    );
    if (!Platform.isAndroid) return;
    final notification = message.notification;
    if (notification == null) return;
    unawaited(
      _notificationService.showNotification(
        title: notification.title ?? '',
        body: notification.body ?? '',
        payload: message.data['payload'] as String?,
      ),
    );
  }

  void _deliverTap(RemoteMessage message) {
    final handler = _onMessageTap;
    if (handler == null) {
      _pendingTap = message;
      return;
    }
    handler(message);
  }

  void _onTokenResolved(String? token) {
    if (token == null || token.isEmpty) {
      return;
    }
    if (kDebugMode) {
      // Full token in debug so it can be pasted into Firebase Console →
      // "Send test message". Masked otherwise (install identifier).
      logger.i('[FCM] token=$token');
    } else {
      logger.i('[FCM] token=${_mask(token)}');
    }
    final sink = onToken;
    if (sink != null) {
      unawaited(
        sink(token).catchError(
          (Object e, StackTrace s) =>
              _reportError('[FCM] onToken failed', e, s),
        ),
      );
    }
  }

  static void _reportError(String message, Object error, StackTrace stack) {
    logger.e(message, error: error, stackTrace: stack);
    reportNonFatal(error, stack, reason: message);
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onMessageOpenedSub?.cancel();
    await _onTokenRefreshSub?.cancel();
    _onMessageSub = null;
    _onMessageOpenedSub = null;
    _onTokenRefreshSub = null;
    _permissionRequested = false;
    _completed = false;
  }

  /// `<first6>…<last4>`; `<null>` for empty.
  static String _mask(String? value) {
    if (value == null || value.isEmpty) return '<null>';
    if (value.length <= 10) return value;
    return '${value.substring(0, 6)}…${value.substring(value.length - 4)}';
  }
}
