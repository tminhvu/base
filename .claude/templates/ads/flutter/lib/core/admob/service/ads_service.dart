// lib/core/admob/service/ads_service.dart
// ╔══════════════════════════════════════════════════════════════╗
// ║  ads_service.dart — Ads SDK init (Adjust, MyAds, GDPR, ATT)  ║
// ║                                                              ║
// ║  PLATFORM RULES (enforced below):                            ║
// ║   • iOS  → MUST show the pre-ATT explainer dialog and call   ║
// ║            requestTrackingAuthorization (App Tracking        ║
// ║            Transparency). Both are gated `if (Platform.isIOS)`║
// ║   • Android → NO ATT flow. The ATT methods early-return on   ║
// ║            Android so tracking-authorization never runs.     ║
// ║                                                              ║
// ║  All real Adjust app tokens / consent test-device IDs were   ║
// ║  removed — replace the {{PLACEHOLDERS}} with your values.    ║
// ╚══════════════════════════════════════════════════════════════╝

import 'dart:async';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_adjust/flutter_adjust.dart';
import 'package:flutter_ads/ads_flutter.dart';
import 'package:iabtcf_consent_info/iabtcf_consent_info.dart';

import '../ads/ad_enums.dart';
import '../ads/ads_flags.dart';
import '../model/ad_config.dart';

/// All ads-SDK initialization in one place. Each method can be called
/// independently or sequenced by your own service initializer.
class AdsService {
  AdsService._();

  /// GDPR consent state — other services can read this.
  static bool isAdmobConsent = true;

  // ─── Step: Adjust ─────────────────────────────────────────────
  /// Initialize the Adjust SDK.
  ///
  /// Pass YOUR Adjust app token from the call site — never hardcode it here.
  /// EXAMPLE:
  ///   AdsService.initAdjust(
  ///     appFlavor: appFlavor,
  ///     appToken: const AdjustToken('{{ADJUST_APP_TOKEN}}'),
  ///   );
  static Future<void> initAdjust({
    String? appFlavor,
    required AdjustToken appToken,
    AdOptions? adOptions,
  }) async {
    final adjustEnvironment = appFlavor == 'dev'
        ? AdjustEnvironment.sandbox
        : AdjustEnvironment.production;

    await AdjustUtil.instance.initialize(
      environment: adjustEnvironment,
      appToken: appToken,
      adOptions: adOptions,
    );
    debugPrint('[AdsService] ✅ Adjust initialized');
  }

  // ─── Step: MyAds.instance.initialize ──────────────────────────
  /// Initialize the MyAds (flutter_ads) SDK. Skipped in a build fixed to
  /// `ADS_MODE=none`, so that build makes no ad requests at all.
  static Future<void> initMyAds({
    required GlobalKey<NavigatorState> navigatorKey,
    required AdConfig adConfig,
    int interIntervalInSeconds = 40,
    List<AdFloorConfig>? interSplashAdFloors,
  }) async {
    if (!AdsFlags.instance.adsEnabled) {
      debugPrint('[AdsService] ⏭️ ADS_MODE=none: ads SDK not started');
      return;
    }
    await MyAds.instance.initialize(
      interSplashAdFloors: interSplashAdFloors ?? [],
      adMobAdRequest: const AdRequest(httpTimeoutMillis: 30000),
      timeShowAdInterAfterAdOpen: 15,
      admobConfiguration: RequestConfiguration(),
      navigatorKey: navigatorKey,
      interIntervalInSeconds: interIntervalInSeconds,
      reloadNativeAdWhenClicked: true,
    );
    MyAds.instance.events.listen((event) {
      if (event.status.isPaid &&
          (event.adFloors?.isNotEmpty ?? false) &&
          event.valueMicros != null &&
          event.currencyCode != null) {
        AdjustUtil.instance.trackAdRevenue(
          value: event.valueMicros! / 1000000,
          currencyCode: event.currencyCode!,
        );
        AdjustUtil.instance.trackImpressionEvent(
          value: event.valueMicros! / 1000000,
          currencyCode: event.currencyCode!,
        );
        FirebaseAnalytics.instance.logEvent(
          name: 'ad_impression',
          parameters: {
            'value': event.valueMicros! / 1000000,
            'currency_code': event.currencyCode ?? 'N/A',
          },
        );
      }
    });
    MyAds.instance.initAppOpenAd(
      adFloors: adConfig.getAds(AdMobKeys.openResume.adKey),
    );
    debugPrint('[AdsService] ✅ MyAds initialized');
  }

  // ─── Step: Consent (GDPR / CMP) ───────────────────────────────
  /// Check and show the GDPR consent form (Google UMP).
  static Future<void> checkAndShowConsent() async {
    final completer = Completer<void>();
    final params = ConsentRequestParameters(
      // EXAMPLE: force the EEA geography + a test device while developing.
      // Replace {{CONSENT_TEST_DEVICE_HASHED_ID}} with the hashed device id
      // printed in your logcat/console, or remove debugSettings for release.
      consentDebugSettings: ConsentDebugSettings(
        debugGeography: DebugGeography.debugGeographyEea,
        testIdentifiers: ['{{CONSENT_TEST_DEVICE_HASHED_ID}}'],
      ),
    );

    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        if (await ConsentInformation.instance.isConsentFormAvailable()) {
          debugPrint('[AdsService] Loading consent form...');
          _loadConsentForm(completer);
        } else {
          debugPrint('[AdsService] No consent form available');
          completer.complete();
        }
      },
      (FormError error) {
        debugPrint('[AdsService] Consent error: ${error.message}');
        completer.complete();
      },
    );

    await completer.future;
    debugPrint('[AdsService] ✅ Consent check completed');
  }

  static Future<void> _loadConsentForm(Completer<void> completer) async {
    ConsentForm.loadConsentForm(
      (ConsentForm consentForm) async {
        final status = await ConsentInformation.instance.getConsentStatus();
        if (status == ConsentStatus.required) {
          consentForm.show((formError) {
            if (formError != null) {
              _loadConsentForm(completer);
            } else {
              completer.complete();
            }
          });
        } else if (status == ConsentStatus.obtained) {
          final canShowAd = await _checkUserAccept();
          if (!canShowAd) {
            consentForm.show((formError) {
              if (formError != null) {
                _loadConsentForm(completer);
              } else {
                completer.complete();
              }
            });
          } else {
            completer.complete();
          }
        } else {
          completer.complete();
        }
      },
      (FormError formError) {
        debugPrint('[AdsService] Consent form error: ${formError.message}');
        completer.complete();
      },
    );
  }

  /// Whether the user accepted consent (IAB TCF).
  static Future<bool> _checkUserAccept() async {
    try {
      final info =
          (await IabtcfConsentInfo.instance.currentConsentInfo())!
              as ConsentInfo;
      if (info.purposeConsents.contains(
        DataUsagePurpose.storeAndAccessInformationOnADevice,
      )) {
        if (info.purposeLegitimateInterests.contains(
              DataUsagePurpose.selectBasicAds,
            ) &&
            info.purposeLegitimateInterests.contains(
              DataUsagePurpose.measureAdPerformance,
            ) &&
            info.purposeLegitimateInterests.contains(
              DataUsagePurpose.applyMarketResearchToGenerateAudienceInsights,
            ) &&
            info.purposeLegitimateInterests.contains(
              DataUsagePurpose.developAndImproveProducts,
            )) {
          isAdmobConsent = true;
          return true;
        }
      }
      isAdmobConsent = false;
      MyAds.instance.appLifecycleReactor?.setShouldShow(false);
      return false;
    } on Exception {
      isAdmobConsent = true;
      return true;
    }
  }

  // ─── Step: Custom Tracking Dialog (iOS ONLY) ──────────────────
  /// Pre-ATT explainer dialog shown BEFORE the system ATT prompt.
  ///
  /// iOS ONLY: this early-returns on Android — there is no ATT flow on
  /// Android. Only shows when tracking status == notDetermined.
  static Future<void> showTrackingDialog(BuildContext context) async {
    if (!Platform.isIOS) {
      debugPrint('[AdsService] ⏭️ showTrackingDialog skipped (not iOS)');
      return;
    }

    final status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status != TrackingStatus.notDetermined) {
      debugPrint('[AdsService] ⏭️ Tracking already determined: $status');
      return;
    }

    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        actionsAlignment: MainAxisAlignment.center,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        titlePadding: const EdgeInsets.only(left: 42, top: 35, right: 42),
        contentPadding: const EdgeInsets.only(top: 25, left: 35, right: 35),
        actionsPadding: const EdgeInsets.symmetric(
          horizontal: 35,
          vertical: 38,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.0),
        ),
        title: const Text(
          'Our app wants to stay free for you',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
        ),
        content: const Text(
          'Ads help support our business. Tap "Allow" on the next screen '
          'to give permission to show ads that are more relevant to you.',
          style: TextStyle(fontSize: 18, color: Color(0xFF3C4043)),
          textAlign: TextAlign.center,
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                alignment: Alignment.center,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                backgroundColor: const Color(0xFF1967D2),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Continue',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
    debugPrint('[AdsService] ✅ Custom tracking dialog shown');
  }

  // ─── Step: ATT requestTrackingAuthorization (iOS ONLY) ────────
  /// Trigger the iOS system ATT prompt.
  ///
  /// iOS ONLY: this early-returns on Android (no tracking-authorization
  /// flow on Android). Call AFTER [showTrackingDialog].
  static Future<void> requestTrackingAuthorization() async {
    if (!Platform.isIOS) {
      debugPrint(
        '[AdsService] ⏭️ requestTrackingAuthorization skipped (not iOS)',
      );
      return;
    }

    final status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status == TrackingStatus.notDetermined) {
      await Future.delayed(const Duration(milliseconds: 200));
      final result =
          await AppTrackingTransparency.requestTrackingAuthorization();
      debugPrint('[AdsService] ✅ ATT result: $result');
    } else {
      debugPrint('[AdsService] ⏭️ ATT already determined: $status');
    }
  }
}
