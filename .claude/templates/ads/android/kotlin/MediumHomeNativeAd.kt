// path: android/app/src/main/kotlin/<your.package.path>/MediumHomeNativeAd.kt
package {{ANDROID_PACKAGE}}

import ButtonPosition
import android.content.Context
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.TextView
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import {{ANDROID_PACKAGE}}.R
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin.NativeAdFactory

class MediumHomeNativeAd(
        private val context: Context,
        private val buttonPosition: ButtonPosition = ButtonPosition.Bottom,
        private val hasMedia: Boolean = true
) :
        NativeAdFactory {
    override fun createNativeAd(
            nativeAd: NativeAd,
            customOptions: MutableMap<String, Any>?
    ): NativeAdView {
        val adView =
                LayoutInflater.from(context).inflate(R.layout.medium_home_native_ad, null) as NativeAdView

        with(adView) {
            // Set the media view.
            val mediaView = findViewById<MediaView>(R.id.ad_media)
            setMediaView(mediaView)

            // Set other ad assets.
            val headlineView = findViewById<TextView>(R.id.ad_headline)
            setHeadlineView(headlineView)
            val bodyView = findViewById<TextView>(R.id.ad_body)
            setBodyView(bodyView)
            var buttonId: Int;
            if (buttonPosition == ButtonPosition.Top) {
                buttonId = R.id.ad_call_to_action;
                findViewById<Button>(R.id.bottom_ad_call_to_action).visibility = View.GONE
            } else {
                buttonId = R.id.bottom_ad_call_to_action;
                findViewById<Button>(R.id.ad_call_to_action).visibility = View.GONE
            }
            val callToActionView = findViewById<Button>(buttonId)
            setCallToActionView(callToActionView)
//            val iconView = findViewById<ImageView>(R.id.ad_app_icon)
//            setIconView(iconView)

            // The headline and mediaContent are guaranteed to be in every NativeAd.
            headlineView.text = nativeAd.headline

            //Advertiser
            val advertiserView = findViewById<TextView>(R.id.ad_advertiser)
            setAdvertiserView(advertiserView)

            if (hasMedia) {
                mediaView.mediaContent = nativeAd.mediaContent
            } else {
                mediaView.visibility = View.GONE
            }


            // These assets aren't guaranteed to be in every NativeAd, so it's important to
            // check before trying to display them.
            if (nativeAd.body == null) {
                bodyView.visibility = View.INVISIBLE
            } else {
                bodyView.visibility = View.VISIBLE
                bodyView.text = nativeAd.body
            }
            if (nativeAd.callToAction == null) {
                callToActionView.visibility = View.INVISIBLE
            } else {
                callToActionView.visibility = View.VISIBLE
                callToActionView.text = nativeAd.callToAction
            }
            if (nativeAd.advertiser == null) {
                advertiserView.visibility = View.GONE
            } else {
                advertiserView.visibility = View.VISIBLE
                advertiserView.text = nativeAd.advertiser
            }

            setNativeAd(nativeAd)
        }
        return adView
    }
}
