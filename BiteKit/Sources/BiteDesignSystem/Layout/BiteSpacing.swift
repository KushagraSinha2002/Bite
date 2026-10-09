import SwiftUI

/// Spacing on a 4-point scale. Feature code never uses literal spacing values.
public nonisolated enum BiteSpacing {
    /// 4 pt.
    public static let xxSmall: CGFloat = 4
    /// 8 pt.
    public static let xSmall: CGFloat = 8
    /// 12 pt.
    public static let small: CGFloat = 12
    /// 16 pt; the default content margin.
    public static let medium: CGFloat = 16
    /// 24 pt.
    public static let large: CGFloat = 24
    /// 32 pt.
    public static let xLarge: CGFloat = 32
    /// 48 pt.
    public static let xxLarge: CGFloat = 48
}

/// Corner radii, always drawn with continuous (squircle) corners.
public nonisolated enum BiteRadius {
    /// 8 pt, for chips and small controls.
    public static let small: CGFloat = 8
    /// 16 pt, for cards.
    public static let medium: CGFloat = 16
    /// 24 pt, for large cards and bubbles.
    public static let large: CGFloat = 24

    /// A continuous rounded rectangle with the given radius.
    public static func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
