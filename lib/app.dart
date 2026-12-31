// lib/app.dart
import 'package:auto_route/auto_route.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app/app_config.dart';
import 'app/di/di.dart';
import 'app/navigation/app_router.dart';
import 'core/constants/const_globals.dart';
import 'core/enum/env_enum.dart';
import 'core/shared/utils/app_text_scaler.dart';
import 'core/shared/utils/hidden_navigation_bar.dart';
import 'core/shared/utils/immersive_mode_observer.dart';
import 'core/theme/app_theme.dart';
import 'data/sources/local_data_source.dart';
import 'features/common/bloc/localization_bloc.dart';
import 'l10n/app_localizations.dart';

/// Root application widget.
///
/// Resolves the router from GetIt, drives the locale from
/// [LocalizationBloc], follows the phone's text size up to 200%
/// (`appTextScaler`), and dismisses the keyboard on outside taps. One [App] is created per flavor entrypoint
/// (`main_dev.dart` / `main_prod.dart`), each passing its [Env].
class App extends StatefulWidget {
  const App({super.key, required this.flavor, required this.locale});

  /// The active flavor — available for env-conditional branching.
  final Env flavor;

  /// What the first frame is in ([savedLocaleOf]), so the app is never seen
  /// in another language first.
  final Locale locale;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  @override
  void initState() {
    super.initState();
    // Re-assert immersiveSticky when the keyboard opens/closes — some OEMs
    // don't re-hide the bars (see ImmersiveModeObserver + AppConfig.init).
    WidgetsBinding.instance.addObserver(ImmersiveModeObserver.instance);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(ImmersiveModeObserver.instance);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => LocalizationBloc(
            getIt<LocalDataSource>(),
            initial: widget.locale,
          ),
        ),
        // EXAMPLE — provide an app-wide singleton cubit from GetIt. Use
        // `.value` so the provider never closes the singleton:
        // BlocProvider<AppStatusCubit>.value(value: getIt<AppStatusCubit>()),
      ],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: BlocBuilder<LocalizationBloc, LocalizationState>(
          builder: (context, localeState) {
            return ScreenUtilInit(
              // TODO(human): set to the design's reference frame (Figma
              // artboard size). Every `.w`/`.h`/`.sp`/`.r` scales against it.
              designSize: const Size(430, 932),
              minTextAdapt: true,
              splitScreenMode: true,
              builder: (context, _) => MaterialApp.router(
                debugShowCheckedModeBanner: false,
                title: appName,
                // Both looks come from the tokens in
                // `core/theme/app_colors.dart`; the phone's setting picks
                // one. An app with one look deletes `darkTheme`.
                theme: appLightTheme,
                darkTheme: appDarkTheme,
                locale: localeState.locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                routerConfig: getIt<AppRouter>().config(
                  navigatorObservers: () => [
                    AutoRouteObserver(),
                    if (AppConfig.getInstance().firebaseReady)
                      FirebaseAnalyticsObserver(
                        analytics: getIt<FirebaseAnalytics>(),
                      ),
                  ],
                ),
                builder: (context, child) => MediaQuery(
                  data: withoutHiddenNavigationBar(MediaQuery.of(context))
                      .copyWith(
                        textScaler: appTextScaler(
                          MediaQuery.textScalerOf(context),
                        ),
                      ),
                  child: child!,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
