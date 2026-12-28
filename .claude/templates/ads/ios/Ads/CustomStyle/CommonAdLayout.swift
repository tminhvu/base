// path: ios/Runner/Ads/CustomStyle/CommonAdLayout.swift
//
//  CommonAdLayout.swift
//  Runner
//
//  Rounded container view used as the root background of native ad layouts.

import Foundation
@IBDesignable
class CommonAdLayout: UIView{
    override func layoutSubviews() {
        layer.cornerRadius = 6
    }
}
