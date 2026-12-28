import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Take over the notification center delegate — required for
    // flutter_local_notifications to display FOREGROUND banners. Without it,
    // notifications firing while the app is open are silently suppressed.
    UNUserNotificationCenter.current().delegate = self

    // APNs registration for FirebaseMessaging. Registers for a device token
    // only — shows NO permission prompt (that is the deferred Dart-side ask,
    // FcmService.requestPermissionIfNeeded). firebase_messaging's swizzling
    // forwards the APNs token to FCM automatically. Until the App ID has the
    // Push Notifications capability + an APNs key is uploaded to Firebase,
    // this fails gracefully (logged, no crash).
    application.registerForRemoteNotifications()

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
