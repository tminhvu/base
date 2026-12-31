import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'app/app_config.dart';
import 'app/di/di.dart';
import 'core/enum/env_enum.dart';
import 'core/shared/utils/crash_reporter.dart';
import 'data/sources/local_data_source.dart';
import 'features/common/bloc/localization_bloc.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // Firebase uses default init — no explicit options passed. Native
      // config (android/app/src/prod/google-services.json + iOS plist
      // copied by the Run Script) is what routes to the prod project.
      await AppConfig.getInstance().init(Env.prod);
      final locale = await savedLocaleOf(getIt<LocalDataSource>());
      runApp(App(flavor: Env.prod, locale: locale));
    },
    (error, stack) {
      // Uncaught zone errors. AppConfig hooks FlutterError.onError +
      // PlatformDispatcher.onError, so this catches only what escapes both —
      // typically errors thrown during boot itself. `adb logcat | grep
      // "zone error"` reveals a pre-runApp hang even in release.
      debugPrint('[main_prod] Uncaught zone error: $error\n$stack');
      reportZoneError(error, stack, reason: 'main_prod zone error');
    },
  );
}
