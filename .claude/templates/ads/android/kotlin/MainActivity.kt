// path: android/app/src/main/kotlin/<your.package.path>/MainActivity.kt
package {{ANDROID_PACKAGE}}

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class MainActivity : FlutterFragmentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val windowInsetsController =
            WindowCompat.getInsetsController(window, window.decorView)
        windowInsetsController.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE

        // TODO(template): If you use a consent / mediation SDK (Unity, IronSource,
        // UMP, etc.) initialize its privacy/consent settings here. The reference
        // project's Unity + IronSource consent calls were removed because they are
        // mediation-specific and out of scope for the core AdMob native layer.
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // TODO(template): Register your own platform MethodChannels here if needed.
        // The reference project's app-specific business channel was removed.

        // --- Google Mobile Ads native ad factories -------------------------
        // The factory id (2nd arg) is the `factoryId` you pass to
        // `NativeAdWidget`/`AdmobAds` on the Dart side. Keep this list in sync
        // with the Dart layer. Remove the factories you do not use.
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomMediumNative",
            MediumNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "TopMediumNative",
            MediumNativeAd(this, ButtonPosition.Top),
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomLargeNative",
            LargeNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "largeNative",
            LargeNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "fullNative",
            FullNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "mediumNative",
            MediumNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "itemNative",
            ItemNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "ExtraNative",
            ExtraNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "SmallNative",
            SmallNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "CategoryNative",
            CategoryNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "ExploreNative",
            ExploreNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomHomeMediumNative",
            MediumHomeNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "TopHomeMediumNative",
            MediumHomeNativeAd(this, ButtonPosition.Top),
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "TopLanguageLargeNative",
            LanguageNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomLanguageLargeNative",
            BottomLanguageNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "TopLanguageSelectLargeNative",
            LanguageSelectNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomLanguageSelectLargeNative",
            BottomLanguageSelectNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomLibraryMediumNative",
            LibraryNativeAd(this)
        )
        GoogleMobileAdsPlugin.registerNativeAdFactory(
            flutterEngine,
            "BottomRecordingMediumNative",
            RecordingNativeAd(this)
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        super.cleanUpFlutterEngine(flutterEngine)
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomMediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "TopMediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomLargeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "largeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "fullNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "mediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "itemNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "ExtraNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "SmallNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "CategoryNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "ExploreNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomHomeMediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "TopHomeMediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "TopLanguageLargeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomLanguageLargeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "TopLanguageSelectLargeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomLanguageSelectLargeNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomLibraryMediumNative")
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, "BottomRecordingMediumNative")
    }
}
