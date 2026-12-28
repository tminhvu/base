// path: ios/Runner/Ads/Factory/FullNativeAdFactory.swift
//
//  FullNativeAdFactory.swift
//  Runner
//
//  Full-bleed native ad layout (large media on top, headline/body/CTA below).

import Foundation
import google_mobile_ads

class FullNativeAdFactory: FLTNativeAdFactory {
    var hasMedia : Bool
    var buttonPosition : ButtonPosition

    init(hasMedia: Bool = true, buttonPosition: ButtonPosition = ButtonPosition.bottom) {
        self.hasMedia = hasMedia
        self.buttonPosition = buttonPosition
    }


    func createNativeAd(_ nativeAd: NativeAd,
        customOptions: [AnyHashable: Any]? = nil) -> NativeAdView? {
        // let viewName = buttonPosition == ButtonPosition.top ? "ExtractTopNativeAdView":"FullBottomNativeAdView"
        let viewName = "FullBottomNativeAdView"
        let nibView = Bundle.main.loadNibNamed(viewName, owner: nil, options: nil)!.first
        let nativeAdView = nibView as! NativeAdView

        (nativeAdView.headlineView as? UILabel)?.text = nativeAd.headline
        if(hasMedia){
            nativeAdView.mediaView?.mediaContent = nativeAd.mediaContent
        } else{
            nativeAdView.mediaView?.isHidden = true
            nativeAdView.mediaView?.removeFromSuperview()
        }

        (nativeAdView.bodyView as? UILabel)?.text = nativeAd.body
        nativeAdView.bodyView?.isHidden = nativeAd.body == nil

        let actionButton = nativeAdView.callToActionView as? UIButton
        actionButton?.setTitle(nativeAd.callToAction, for: .normal)
        actionButton?.setTitleColor(.white, for: .normal)
        actionButton?.layer.masksToBounds = true
        actionButton?.layer.cornerRadius = 16
        actionButton?.backgroundColor = .clear
        if let bgImage = UIImage(named: "cta_background") {
            actionButton?.setBackgroundImage(bgImage, for: .normal)
        }

        actionButton?.isHidden = nativeAd.callToAction == nil


        (nativeAdView.iconView as? UIImageView)?.image = nativeAd.icon?.image
        nativeAdView.iconView?.isHidden = nativeAd.icon == nil


        actionButton?.isUserInteractionEnabled = false

        nativeAdView.nativeAd = nativeAd

        return nativeAdView
    }

}
