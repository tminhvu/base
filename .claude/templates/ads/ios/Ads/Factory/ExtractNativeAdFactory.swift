// path: ios/Runner/Ads/Factory/ExtractNativeAdFactory.swift
//
//  ExtractNativeAdFactory.swift
//  Runner
//
//  Large native ad layout used for full-screen / language-select style
//  placements. CTA position and height are configurable per factory id.

import Foundation
import google_mobile_ads

class ExtractNativeAdFactory: FLTNativeAdFactory {
    var hasMedia : Bool
    var buttonPosition : ButtonPosition
    var isSelectLanguage: Bool
    var buttonHeight: CGFloat

    init(hasMedia: Bool = true, buttonPosition: ButtonPosition = ButtonPosition.bottom, isSelectLanguage: Bool = false, buttonHeight: CGFloat = 50) {
        self.hasMedia = hasMedia
        self.buttonPosition = buttonPosition
        self.isSelectLanguage = isSelectLanguage
        self.buttonHeight = buttonHeight
    }


    func createNativeAd(_ nativeAd: NativeAd,
        customOptions: [AnyHashable: Any]? = nil) -> NativeAdView? {
        let viewName = buttonPosition == ButtonPosition.top ? "ExtractTopNativeAdView":"ExtractBottomNativeAdView"
        // let viewName = "LargeAdView"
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

        (nativeAdView.advertiserView as? UILabel)?.text = nativeAd.advertiser

        let actionButton = nativeAdView.callToActionView as? UIButton
        actionButton?.setTitle(nativeAd.callToAction, for: .normal)
        actionButton?.setTitleColor(.white, for: .normal)
        actionButton?.layer.masksToBounds = true
        actionButton?.layer.cornerRadius = 16
        actionButton?.backgroundColor = .clear

        // Set background image
        if let bgImage = UIImage(named: "cta_background") {
            actionButton?.setBackgroundImage(bgImage, for: .normal)
        }

        actionButton?.isHidden = nativeAd.callToAction == nil

        // Override callToActionView height from XIB
        if let actionButton = actionButton {
            for constraint in actionButton.constraints {
                if constraint.firstAttribute == .height {
                    constraint.constant = buttonHeight
                    break
                }
            }
        }

        (nativeAdView.iconView as? UIImageView)?.image = nativeAd.icon?.image
        nativeAdView.iconView?.isHidden = nativeAd.icon == nil
        nativeAdView.nativeAd = nativeAd

        return nativeAdView
    }

}
