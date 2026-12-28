// lib/core/admob/service/internet_service.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  internet_service.dart — Connectivity tracking               ║
// ║  Listens in realtime, blocks ads + shows a dialog offline.   ║
// ║                                                              ║
// ║  NOTE: the original used an app-specific NetworkDialog        ║
// ║  widget. That dependency was removed and replaced with a      ║
// ║  generic built-in AlertDialog. Swap [_buildNoInternetDialog]  ║
// ║  for your own widget if you want a branded dialog.            ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:rxdart/rxdart.dart';

import '../ads/ad_enums.dart';
import '../ads/overlay_manager.dart';

/// Tracks internet connectivity.
///
/// - Listens to realtime changes via `connectivity_plus`
/// - Exposes [isConnected] for the whole app to react to
/// - Auto shows/dismisses a dialog on loss/restore of internet
///
/// Flags:
/// - [showDialogOnDisconnect] — show a dialog when internet is lost
/// - [barrierDismissible] — allow tap-outside / back to close the dialog
class InternetService {
  InternetService({
    this.showDialogOnDisconnect = true,
    this.barrierDismissible = false,
  });

  /// Show a "no internet" dialog when the connection drops.
  /// `true` → show on loss, auto-close on restore.
  /// `false` → only block ads, no dialog.
  bool showDialogOnDisconnect;

  /// Allow the user to dismiss the dialog (tap outside / back button).
  /// `false` → dialog only auto-closes when internet is restored.
  bool barrierDismissible;

  final BehaviorSubject<bool> _connectivitySubject =
      BehaviorSubject<bool>.seeded(true);

  /// Connectivity stream (true = online, false = offline).
  Stream<bool> get isConnected => _connectivitySubject.stream.distinct();

  /// Current value (synchronous).
  bool get isCurrentlyConnected => _connectivitySubject.value;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  /// Navigator key — used to show/dismiss the dialog from anywhere.
  GlobalKey<NavigatorState>? _navigatorKey;

  /// OverlayManager — used to hide ads while offline.
  OverlayManager? _overlayManager;

  bool _isDialogShowing = false;

  /// Call once during app startup.
  Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    _navigatorKey = navigatorKey;

    try {
      _overlayManager = GetIt.I<OverlayManager>();
    } catch (_) {
      debugPrint('[InternetService] ⚠️ OverlayManager not registered');
    }

    final initialResult = await Connectivity().checkConnectivity();
    final initialConnected = _isConnectedFromResults(initialResult);
    _connectivitySubject.add(initialConnected);

    debugPrint(
      '[InternetService] ✅ Initialized — connected: $initialConnected',
    );

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final connected = _isConnectedFromResults(results);
      final previousConnected = _connectivitySubject.value;

      if (connected != previousConnected) {
        _connectivitySubject.add(connected);
        debugPrint('[InternetService] 🔄 Connectivity changed: $connected');

        if (!connected) {
          _onDisconnected();
        } else {
          _onReconnected();
        }
      }
    });
  }

  bool _isConnectedFromResults(List<ConnectivityResult> results) {
    // Only `none` → offline. Any connection (wifi/mobile/ethernet/vpn) → on.
    return results.isNotEmpty &&
        !results.every((r) => r == ConnectivityResult.none);
  }

  void _onDisconnected() {
    debugPrint('[InternetService] 📴 Internet disconnected');

    // Tell OverlayManager → SmartAdWidget auto-hides.
    _overlayManager?.addOverlay(
      OverlayType.noInternet,
      name: 'No Internet Connection',
    );

    if (showDialogOnDisconnect && !_isDialogShowing) {
      _showNoInternetDialog();
    }
  }

  void _onReconnected() {
    debugPrint('[InternetService] 📶 Internet reconnected');

    _overlayManager?.removeOverlay(OverlayType.noInternet);

    if (_isDialogShowing) {
      _dismissNoInternetDialog();
    }
  }

  void _showNoInternetDialog() {
    final context = _navigatorKey?.currentContext;
    if (context == null) {
      debugPrint('[InternetService] ⚠️ No context available for dialog');
      return;
    }

    _isDialogShowing = true;

    showDialog<void>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) {
        return PopScope(
          canPop: barrierDismissible,
          child: _buildNoInternetDialog(dialogContext),
        );
      },
    ).then((_) {
      // Reset the flag no matter how the dialog was closed.
      _isDialogShowing = false;
    });
  }

  /// Generic built-in "no internet" dialog.
  ///
  /// Replace this with your own branded widget if desired — the rest of the
  /// service only needs it to render and to be dismissable.
  Widget _buildNoInternetDialog(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(
        Icons.wifi_off_rounded,
        size: 48,
        color: Color(0xFFE53935),
      ),
      title: const Text(
        'No Internet Connection',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Color(0xFF212121),
        ),
      ),
      content: const Text(
        'Please check your internet connection and try again.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16, color: Color(0xFF757575)),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (barrierDismissible)
          TextButton(
            onPressed: _dismissNoInternetDialog,
            child: const Text(
              'OK',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  void _dismissNoInternetDialog() {
    if (!_isDialogShowing) return;

    final context = _navigatorKey?.currentContext;
    if (context == null) return;

    Navigator.of(context, rootNavigator: true).pop();
    _isDialogShowing = false;
  }

  void dispose() {
    _connectivitySub?.cancel();
    _connectivitySubject.close();
  }
}
