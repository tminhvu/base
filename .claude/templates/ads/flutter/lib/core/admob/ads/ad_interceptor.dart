// lib/core/admob/ads/ad_interceptor.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ad_interceptor.dart — Throttles rapid ad-related taps       ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:async';
import 'package:rxdart/rxdart.dart';

/// Throttles a stream of click actions so a rapid double-tap can't trigger
/// the wrapped action twice (leading-edge throttle).
class AdClickInterceptor {
  final PublishSubject<Function> _clickSubject = PublishSubject<Function>();
  StreamSubscription? _subscription;
  final Duration throttleDuration;

  AdClickInterceptor({this.throttleDuration = const Duration(seconds: 2)}) {
    _subscription = _clickSubject
        .throttleTime(throttleDuration, trailing: false, leading: true)
        .listen((action) => action());
  }

  void process(Function action) => _clickSubject.add(action);

  void dispose() {
    _subscription?.cancel();
    _clickSubject.close();
  }
}
