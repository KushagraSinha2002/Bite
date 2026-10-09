import SwiftUI

/// Bite's type scale. Every style maps to a Dynamic Type text style, so it scales with
/// the user's text size setting.
nonisolated extension Font {
    /// Screen titles: Large Title, bold, expanded width (as in Apple's Wishlist sample).
    public static let biteDisplay = Font.largeTitle.weight(.bold).width(.expanded)
    /// Section titles: Title 2, semibold, expanded width.
    public static let biteTitle = Font.title2.weight(.semibold).width(.expanded)
    /// Row titles and emphasis.
    public static let biteHeadline = Font.headline
    /// Body text.
    public static let biteBody = Font.body
    /// Secondary body text.
    public static let biteCallout = Font.callout
    /// Captions and metadata.
    public static let biteCaption = Font.caption
    /// Large numbers such as today's calories, with fixed-width digits.
    public static let biteNumeral = Font.title.weight(.semibold).monospacedDigit()
}
