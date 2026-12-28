// lib/core/connectivity/connectivity_service.dart
//
// Headless connectivity watcher (state logic only, without overlay UI).
// Mount any "offline" banner / dialog in the app layer by listening to
// [onlineStream] / [onReconnect].
//
// "Offline" = `onConnectivityChanged` reports an empty list or only
// `ConnectivityResult.none` — a TRANSPORT-level check (is a network interface
// up), not real reachability: a captive-portal WiFi still counts as online.
// Good enough for "WiFi off / airplane mode"; add a ping on top if you need
// true reachability.

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:rxdart/rxdart.dart';

import '../shared/utils/crash_reporter.dart';
import '../shared/utils/logger_helper.dart';

class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  /// Seeded `true` so nothing flashes "offline" before the first check.
  final BehaviorSubject<bool> _online = BehaviorSubject<bool>.seeded(true);
  final StreamController<void> _reconnect = StreamController<void>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _started = false;

  /// Current transport state.
  bool get isOnline => _online.value;

  /// Distinct online/offline transitions (replays the latest to new
  /// listeners).
  Stream<bool> get onlineStream => _online.stream.distinct();

  /// Fires once on every offline → online flip — hook refetches here.
  Stream<void> get onReconnect => _reconnect.stream;

  /// Starts listening. Idempotent. Never throws.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    _sub = _connectivity.onConnectivityChanged.listen(
      _handle,
      onError: (Object e, StackTrace st) =>
          _report('[Connectivity] stream error', e, st),
    );
    // `onConnectivityChanged` only fires on TRANSITIONS — launching in
    // airplane mode emits nothing, so seed with an explicit check.
    try {
      _handle(await _connectivity.checkConnectivity());
    } on Object catch (e, st) {
      _report('[Connectivity] initial check failed', e, st);
    }
  }

  void _handle(List<ConnectivityResult> results) {
    final online =
        results.isNotEmpty && results.any((r) => r != ConnectivityResult.none);
    final wasOnline = _online.value;
    if (online == wasOnline) return;
    _online.add(online);
    if (online) {
      _reconnect.add(null);
    }
  }

  void _report(String message, Object e, StackTrace st) {
    logger.e(message, error: e, stackTrace: st);
    reportNonFatal(e, st, reason: message);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _online.close();
    await _reconnect.close();
  }
}
