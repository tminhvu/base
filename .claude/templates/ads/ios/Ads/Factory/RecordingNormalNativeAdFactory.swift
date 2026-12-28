// path: ios/Runner/Ads/Factory/RecordingNormalNativeAdFactory.swift
//
//  RecordingNormalNativeAdFactory.swift
//  Runner
//
//  Medium native ad variant for "recording"-style screens.

import Foundation
import google_mobile_ads

class RecordingNormalNativeAdFactory: FLTNativeAdFactory {
    var hasMedia : Bool
    var buttonPosition : ButtonPosition

    init(hasMedia: Bool = true, buttonPosition: ButtonPosition = ButtonPosition.bottom) {
        self.hasMedia = hasMedia
        self.buttonPosition = buttonPosition
    }


    func createNativeAd(_ nativeAd: NativeAd,
        customOptions: [AnyHashable: Any]? = nil) -> NativeAdView? {
        let viewName = "RecordingNormalBottomNativeAdView"
        let nibView = Bundle.main.loadNibNamed(viewName, owner: nil, options: nil)!.first
        let nativeAdView = nibView as! NativeAdView

        (nativeAdView.headlineView as? UILabel)?.text = nativeAd.headline
        nativeAdView.mediaView?.mediaContent = nativeAd.mediaContent

        (nativeAdView.bodyView as? UILabel)?.text = nativeAd.body
        nativeAdView.bodyView?.isHidden = nativeAd.body == nil
        nativeAdView.bodyView?.sizeToFit()

        let actionButton = nativeAdView.callToActionView as? UIButton
        actionButton?.setTitle(nativeAd.callToAction, for: .normal)
        actionButton?.setTitleColor(.white, for: .normal)
        actionButton?.layer.masksToBounds = true
        actionButton?.layer.cornerRadius = 10
        actionButton?.backgroundColor = .clear
        if let bgImage = UIImage(named: "cta_background") {
            actionButton?.setBackgroundImage(bgImage, for: .normal)
        }
        actionButton?.isHidden = nativeAd.callToAction == nil

        (nativeAdView.iconView as? UIImageView)?.image = nativeAd.icon?.image
        nativeAdView.iconView?.isHidden = nativeAd.icon == nil
        nativeAdView.nativeAd = nativeAd

        nativeAdView.nativeAd = nativeAd

        return nativeAdView
    }
}
