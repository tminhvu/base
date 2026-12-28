// path: ios/Runner/Ads/Factory/NormalNativeAdFactory.swift
//
//  NormalNativeAdFactory.swift
//  Runner
//
//  Medium native ad layout with media; CTA position (top/bottom) and
//  button height are configurable per registered factory id.

import Foundation
import google_mobile_ads

class NormalNativeAdFactory: FLTNativeAdFactory {
    var hasMedia : Bool
    var buttonPosition : ButtonPosition
    var buttonHeight: CGFloat

    init(hasMedia: Bool = true, buttonPosition: ButtonPosition = ButtonPosition.bottom, buttonHeight: CGFloat = 45) {
        self.hasMedia = hasMedia
        self.buttonPosition = buttonPosition
        self.buttonHeight = buttonHeight
    }


    func createNativeAd(_ nativeAd: NativeAd,
        customOptions: [AnyHashable: Any]? = nil) -> NativeAdView? {
        let viewName = buttonPosition == ButtonPosition.top ? "NormalTopNativeAdView":"NormalBottomNativeAdView"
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

        nativeAdView.nativeAd = nativeAd

        return nativeAdView
    }
}
