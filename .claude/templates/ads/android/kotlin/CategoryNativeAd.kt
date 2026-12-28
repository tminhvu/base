// path: android/app/src/main/kotlin/<your.package.path>/CategoryNativeAd.kt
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

class CategoryNativeAd(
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
                LayoutInflater.from(context).inflate(R.layout.category_native_ad, null) as NativeAdView

        with(adView) {
            // Set the media view.
            val mediaView = findViewById<MediaView>(R.id.ad_media)
            setMediaView(mediaView)

            //Header
            val headlineView = findViewById<TextView>(R.id.ad_headline)
            setHeadlineView(headlineView)
            //Boby
            val bodyView = findViewById<TextView>(R.id.ad_body)
            setBodyView(bodyView)
            //Btn
            var buttonId: Int;
                buttonId = R.id.ad_call_to_action;
            val callToActionView = findViewById<Button>(buttonId)
            setCallToActionView(callToActionView)
            //Advertiser
            val advertiserView = findViewById<TextView>(R.id.ad_advertiser)
            setAdvertiserView(advertiserView)

            // The headline and mediaContent are guaranteed to be in every NativeAd.
            headlineView.text = nativeAd.headline

            if (hasMedia) {
                mediaView.mediaContent = nativeAd.mediaContent
            } else {
                mediaView.visibility = View.GONE
            }


            // These assets aren't guaranteed to be in every NativeAd, so it's important to
            // check before trying to display them.
            if (nativeAd.body == null) {
                bodyView.visibility = View.GONE
            } else {
                bodyView.visibility = View.VISIBLE
                bodyView.text = nativeAd.body
            }
            if (nativeAd.headline == null) {
                headlineView.visibility = View.GONE
            } else {
                headlineView.visibility = View.VISIBLE
                headlineView.text = nativeAd.headline
            }
            if (nativeAd.advertiser == null) {
                advertiserView.visibility = View.GONE
            } else {
                advertiserView.visibility = View.VISIBLE
                advertiserView.text = nativeAd.advertiser
            }
            if (nativeAd.callToAction == null) {
                callToActionView.visibility = View.INVISIBLE
            } else {
                callToActionView.visibility = View.VISIBLE
                callToActionView.text = nativeAd.callToAction
            }

//            if (nativeAd.icon == null) {
//                iconView.visibility = View.GONE
//            } else {
//                // attributionViewSmall.setVisibility(View.VISIBLE);
//                // getAttributionViewLarge().setVisibility(View.VISIBLE);
//                iconView.setImageDrawable(nativeAd.icon!!.drawable)
//                iconView.visibility = View.VISIBLE
//            }

            setNativeAd(nativeAd)
        }
        return adView
    }
}
