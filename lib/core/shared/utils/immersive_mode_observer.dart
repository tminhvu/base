import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// [WidgetsBindingObserver] that re-applies fullscreen mode whenever the
/// keyboard (IME) opens or closes.
///
/// The app enables [SystemUiMode.immersiveSticky] once at boot (see
/// `AppConfig.init` in `lib/app/app_config.dart`). Opening the keyboard makes
/// Android show the status + nav bars; in immersiveSticky they should hide
/// again on their own, but SOME OEM devices keep the nav bar visible. This
/// re-asserts immersiveSticky at the moment the keyboard changes state.
///
/// Runs only on the open↔closed transitions (not every [didChangeMetrics]
/// frame) to avoid spamming the platform channel during the keyboard
/// animation.
///
/// NOTE: the mode here must match the one set in `AppConfig.init`. If you
/// switch that to `SystemUiMode.manual` / `edgeToEdge`, remove this observer
/// (in `lib/app.dart`) or it will force immersiveSticky back.
class ImmersiveModeObserver with WidgetsBindingObserver {
  ImmersiveModeObserver._();

  static final ImmersiveModeObserver instance = ImmersiveModeObserver._();

  bool _keyboardOpen = false;

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) {
      return;
    }
    final isOpen = view.viewInsets.bottom > 0.0;
    if (isOpen == _keyboardOpen) {
      return;
    }
    _keyboardOpen = isOpen;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}
