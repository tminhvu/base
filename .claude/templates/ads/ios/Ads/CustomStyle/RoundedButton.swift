// path: ios/Runner/Ads/CustomStyle/RoundedButton.swift
//
//  RoundedButton.swift
//  Runner
//
//  IBDesignable button with a fixed corner radius for native ad CTAs.

import Foundation
@IBDesignable
class RoundedButton : UIButton{
    override func layoutSubviews() {
        layer.cornerRadius = 10
    }
}
