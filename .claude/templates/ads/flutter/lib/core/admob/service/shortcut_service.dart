// lib/core/admob/service/shortcut_service.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  shortcut_service.dart — App Shortcuts (Quick Actions)       ║
// ║                                                              ║
// ║  ⚠️  ANDROID-ONLY by design. Every public method short-      ║
// ║  circuits on non-Android via `Platform.isAndroid`, so iOS    ║
// ║  NEVER initializes, registers, or handles shortcuts here.    ║
// ║  (The original tied this to an app-specific "uninstall"      ║
// ║  flow + a concrete route — that business was removed and     ║
// ║  replaced with a generic, injectable shortcut + callback.)   ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:quick_actions/quick_actions.dart';

/// One configurable home-screen shortcut.
class AppShortcut {
  const AppShortcut({
    required this.type,
    required this.localizedTitle,
    this.icon,
  });

  /// Unique action type string (returned to the handler when tapped).
  final String type;
  final String localizedTitle;

  /// Android drawable resource name (e.g. 'ic_shortcut'). Optional.
  final String? icon;
}

/// Service that owns Quick Actions (App Shortcuts).
///
/// ANDROID-ONLY. On iOS every method returns early — do not rely on this for
/// iOS shortcut handling.
///
/// Register in GetIt, inject into [AdLifecycleObserver]:
/// ```dart
/// final shortcuts = ShortcutService(
///   shortcuts: const [
///     AppShortcut(type: 'open_feature', localizedTitle: 'Open', icon: 'ic_x'),
///   ],
///   onShortcut: (type) {
///     // your navigation here
///   },
/// );
/// ```
class ShortcutService {
  ShortcutService({this.shortcuts = const [], this.onShortcut});

  /// Shortcut items to register with the OS (Android only).
  final List<AppShortcut> shortcuts;

  /// Called when the app is resumed via a shortcut tap, with the tapped
  /// shortcut's [AppShortcut.type]. Wire your navigation here.
  final void Function(String type)? onShortcut;

  final QuickActions _quickActions = const QuickActions();

  /// The shortcut type the user last tapped (consumed in [handleOnResume]).
  String? _pendingShortcutType;

  /// True when the user tapped a home-screen shortcut.
  bool get isClickShortCutApp => _pendingShortcutType != null;

  // ─────────────────────────────────────────────
  // 🔧 Initialize — register the tap handler (Android only)
  // ─────────────────────────────────────────────

  /// Register the Quick Actions handler. ANDROID ONLY — returns on iOS.
  ///
  /// On tap: remember the type + disable the AppOpen ad so it doesn't show
  /// on the resume that the shortcut triggers.
  void initialize() {
    if (!Platform.isAndroid) return;

    try {
      _quickActions.initialize((String type) {
        _pendingShortcutType = type;
        MyAds.instance.appLifecycleReactor?.setShouldShow(false);
        debugPrint('[ShortcutService] ✅ Shortcut clicked: $type');
      });
      debugPrint('[ShortcutService] ✅ Handler initialized');
    } on Exception catch (e, stack) {
      if (kDebugMode) {
        debugPrint('[ShortcutService] ❌ Init error: $e\n$stack');
      }
    }
  }

  // ─────────────────────────────────────────────
  // 📋 Register shortcuts with the OS (Android only)
  // ─────────────────────────────────────────────

  /// Register [shortcuts] with the OS. ANDROID ONLY — returns on iOS.
  void setupShortcuts() {
    if (!Platform.isAndroid) return;
    if (shortcuts.isEmpty) return;

    Future(() async {
      try {
        _quickActions.setShortcutItems(
          shortcuts
              .map(
                (s) => ShortcutItem(
                  type: s.type,
                  localizedTitle: s.localizedTitle,
                  icon: s.icon,
                ),
              )
              .toList(),
        );
        debugPrint('[ShortcutService] ✅ Shortcuts registered');
      } on Exception catch (e, stack) {
        debugPrint(
          '[ShortcutService] ❌ Failed to register shortcuts: $e\n$stack',
        );
      }
    });
  }

  /// Clear all registered shortcuts. ANDROID ONLY — returns on iOS.
  void clearShortcuts() {
    if (!Platform.isAndroid) return;
    _quickActions.clearShortcutItems();
  }

  // ─────────────────────────────────────────────
  // 🔄 Lifecycle — handle app resume from a shortcut
  // ─────────────────────────────────────────────

  /// Handle a pending shortcut when the app resumed. ANDROID ONLY.
  ///
  /// Disables the AppOpen ad, then invokes [onShortcut] with the tapped
  /// type so the host app can navigate. Called from
  /// [AdLifecycleObserver.didChangeAppLifecycleState].
  void handleOnResume() {
    if (!Platform.isAndroid) return;

    final type = _pendingShortcutType;
    if (type == null) return;

    MyAds.instance.appLifecycleReactor?.setShouldShow(false);
    _pendingShortcutType = null;
    onShortcut?.call(type);
    debugPrint('[ShortcutService] ✅ Handled shortcut resume: $type');
  }
}
