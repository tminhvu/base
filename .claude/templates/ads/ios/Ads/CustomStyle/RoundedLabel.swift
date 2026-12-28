// path: ios/Runner/Ads/CustomStyle/RoundedLabel.swift
//
//  RoundedLabel.swift
//  Runner
//
//  IBDesignable label with per-corner rounding and text insets.
//  Used for the "Ad" badge on native ad layouts.

import Foundation
import UIKit

@IBDesignable
class RoundedLabel: UILabel {

    var cornerRadiusValue : CGFloat = 0
    var corners : UIRectCorner = []
    @IBInspectable public var textInsetLeft: CGFloat = 0
    @IBInspectable public var textInsetRight: CGFloat = 0
    @IBInspectable public var textInsetTop: CGFloat = 0
    @IBInspectable public var textInsetBottom: CGFloat = 0

    @IBInspectable public var cornerRadius : CGFloat {
        get {
            return cornerRadiusValue
        }
        set {
            cornerRadiusValue = newValue
        }
    }

    @IBInspectable public var topLeft : Bool {
        get {
            return corners.contains(.topLeft)
        }
        set {
            setCorner(newValue: newValue, for: .topLeft)
        }
    }

    @IBInspectable public var topRight : Bool {
        get {
            return corners.contains(.topRight)
        }
        set {
            setCorner(newValue: newValue, for: .topRight)
        }
    }

    @IBInspectable public var bottomLeft : Bool {
        get {
            return corners.contains(.bottomLeft)
        }
        set {
            setCorner(newValue: newValue, for: .bottomLeft)
        }
    }

    @IBInspectable public var bottomRight : Bool {
        get {
            return corners.contains(.bottomRight)
        }
        set {
            setCorner(newValue: newValue, for: .bottomRight)
        }
    }

    func setCorner(newValue: Bool, for corner: UIRectCorner) {
        if newValue {
            addRectCorner(corner: corner)
        } else {
            removeRectCorner(corner: corner)
        }
    }

    func addRectCorner(corner: UIRectCorner) {
        corners.insert(corner)
        updateCorners()
    }

    func removeRectCorner(corner: UIRectCorner) {
        if corners.contains(corner) {
            corners.remove(corner)
            updateCorners()
        }
    }

    func updateCorners() {
        let path = UIBezierPath()
        let rect = bounds
        let baseInset = min(cornerRadiusValue, min(rect.width, rect.height) / 2)
        let emphasizedInset = min(baseInset * 10, min(rect.width, rect.height) / 2)

        func insetForCorner(_ corner: UIRectCorner) -> CGFloat {
            if corner == .topLeft || corner == .bottomRight {
                return corners.contains(corner) ? emphasizedInset : 0
            }
            return corners.contains(corner) ? baseInset : 0
        }

        let topLeftInset = insetForCorner(.topLeft)
        let topRightInset = insetForCorner(.topRight)
        let bottomLeftInset = insetForCorner(.bottomLeft)
        let bottomRightInset = insetForCorner(.bottomRight)

        func controlInset(for inset: CGFloat) -> CGFloat {
            inset * 0.5522847498
        }

        path.move(to: CGPoint(x: topLeftInset > 0 ? topLeftInset : rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: topRightInset > 0 ? rect.maxX - topRightInset : rect.maxX, y: rect.minY))

        if corners.contains(.topRight) {
            let controlInset = controlInset(for: topRightInset)
            path.addCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY + topRightInset),
                controlPoint1: CGPoint(x: rect.maxX - topRightInset + controlInset, y: rect.minY),
                controlPoint2: CGPoint(x: rect.maxX, y: rect.minY + topRightInset - controlInset)
            )
        }

        path.addLine(to: CGPoint(x: rect.maxX, y: bottomRightInset > 0 ? rect.maxY - bottomRightInset : rect.maxY))

        if corners.contains(.bottomRight) {
            let controlInset = controlInset(for: bottomRightInset)
            path.addCurve(
                to: CGPoint(x: rect.maxX - bottomRightInset, y: rect.maxY),
                controlPoint1: CGPoint(x: rect.maxX, y: rect.maxY - bottomRightInset + controlInset),
                controlPoint2: CGPoint(x: rect.maxX - bottomRightInset + controlInset, y: rect.maxY)
            )
        }

        path.addLine(to: CGPoint(x: bottomLeftInset > 0 ? rect.minX + bottomLeftInset : rect.minX, y: rect.maxY))

        if corners.contains(.bottomLeft) {
            let controlInset = controlInset(for: bottomLeftInset)
            path.addCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY - bottomLeftInset),
                controlPoint1: CGPoint(x: rect.minX + bottomLeftInset - controlInset, y: rect.maxY),
                controlPoint2: CGPoint(x: rect.minX, y: rect.maxY - bottomLeftInset + controlInset)
            )
        }

        path.addLine(to: CGPoint(x: rect.minX, y: topLeftInset > 0 ? rect.minY + topLeftInset : rect.minY))

        if corners.contains(.topLeft) {
            let controlInset = controlInset(for: topLeftInset)
            path.addCurve(
                to: CGPoint(x: rect.minX + topLeftInset, y: rect.minY),
                controlPoint1: CGPoint(x: rect.minX, y: rect.minY + topLeftInset - controlInset),
                controlPoint2: CGPoint(x: rect.minX + topLeftInset - controlInset, y: rect.minY)
            )
        }

        path.close()
        let mask = CAShapeLayer()
        mask.path = path.cgPath
        self.layer.mask = mask
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateCorners()
    }

    override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        let insets = UIEdgeInsets(top: textInsetTop, left: textInsetLeft, bottom: textInsetBottom, right: textInsetRight)
        let insetBounds = bounds.inset(by: insets)
        let textRect = super.textRect(forBounds: insetBounds, limitedToNumberOfLines: numberOfLines)
        return textRect
    }

    override func drawText(in rect: CGRect) {
        let insets = UIEdgeInsets(top: textInsetTop, left: textInsetLeft, bottom: textInsetBottom, right: textInsetRight)
        super.drawText(in: rect.inset(by: insets))
    }

}
