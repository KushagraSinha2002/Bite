import SwiftUI

/// The palette from PRODUCT_DIRECTION section 9.
///
/// Contrast rules, enforced by `BiteDesignSystemTests`:
/// - `textPrimary` and `textSecondary` may sit on `background`, `surface`, `surfaceMuted` and `brandSoft`.
/// - `textOnBrand` sits on `brandOrangeStrong`.
/// - Accent colors used as text (`brandOrangeStrong`, `plum`, `sage`, macro colors) sit only on
///   `background` or `surface`.
/// - White system content (prominent glass buttons) sits on `prominentFill`.
/// - `brandOrange` is decorative only; never put text on it.
nonisolated extension BiteColor {
    /// App background.
    public static let background = BiteColor(light: 0xFFF8F0, dark: 0x121416)
    /// Cards and sheets.
    public static let surface = BiteColor(light: 0xFFFFFF, dark: 0x1B1D20)
    /// Secondary surfaces and grouped rows.
    public static let surfaceMuted = BiteColor(light: 0xF4EEF2, dark: 0x282329)
    /// Primary text.
    public static let textPrimary = BiteColor(light: 0x27242B, dark: 0xF7F4EF)
    /// Secondary text.
    public static let textSecondary = BiteColor(light: 0x686169, dark: 0xC8C0BC)
    /// Text and symbols on ``brandOrangeStrong``.
    public static let textOnBrand = BiteColor(light: 0xFFFFFF, dark: 0x27242B)
    /// Bite's orange; decorative fills only.
    public static let brandOrange = BiteColor(light: 0xE85D24, dark: 0xFF9B54)
    /// Orange for buttons, tint and accent text.
    public static let brandOrangeStrong = BiteColor(light: 0xC84616, dark: 0xFFB47A)
    /// Tint for `.glassProminent` buttons, which always draw white content; the same in both modes.
    public static let prominentFill = BiteColor(light: 0xC84616, dark: 0xC84616)
    /// Soft orange backgrounds, such as highlights.
    public static let brandSoft = BiteColor(light: 0xFFD8BF, dark: 0x4B2C20)
    /// Secondary accent.
    public static let plum = BiteColor(light: 0x7C3E66, dark: 0xD9A5CA)
    /// Positive and calm accent.
    public static let sage = BiteColor(light: 0x2C6E63, dark: 0x88C8BC)
    /// Hairlines and separators.
    public static let divider = BiteColor(light: 0xE7DDD8, dark: 0x34373A)
    /// Calories in charts and labels.
    public static let macroCalories = BiteColor(light: 0xC84616, dark: 0xFFB47A)
    /// Protein in charts and labels.
    public static let macroProtein = BiteColor(light: 0x2F6DB5, dark: 0x8DB8F0)
    /// Carbohydrates in charts and labels.
    public static let macroCarbohydrates = BiteColor(light: 0x946000, dark: 0xF2C46D)
    /// Fat in charts and labels.
    public static let macroFat = BiteColor(light: 0x7C3E66, dark: 0xD9A5CA)
}

extension ShapeStyle where Self == BiteColor {
    /// App background.
    public static var biteBackground: BiteColor { .background }
    /// Cards and sheets.
    public static var biteSurface: BiteColor { .surface }
    /// Secondary surfaces and grouped rows.
    public static var biteSurfaceMuted: BiteColor { .surfaceMuted }
    /// Primary text.
    public static var biteTextPrimary: BiteColor { .textPrimary }
    /// Secondary text.
    public static var biteTextSecondary: BiteColor { .textSecondary }
    /// Text and symbols on ``BiteColor/brandOrangeStrong``.
    public static var biteTextOnBrand: BiteColor { .textOnBrand }
    /// Bite's orange; decorative fills only.
    public static var biteBrandOrange: BiteColor { .brandOrange }
    /// Orange for buttons, tint and accent text.
    public static var biteBrandOrangeStrong: BiteColor { .brandOrangeStrong }
    /// Tint for `.glassProminent` buttons.
    public static var biteProminentFill: BiteColor { .prominentFill }
    /// Soft orange backgrounds.
    public static var biteBrandSoft: BiteColor { .brandSoft }
    /// Secondary accent.
    public static var bitePlum: BiteColor { .plum }
    /// Positive and calm accent.
    public static var biteSage: BiteColor { .sage }
    /// Hairlines and separators.
    public static var biteDivider: BiteColor { .divider }
    /// Calories.
    public static var biteMacroCalories: BiteColor { .macroCalories }
    /// Protein.
    public static var biteMacroProtein: BiteColor { .macroProtein }
    /// Carbohydrates.
    public static var biteMacroCarbohydrates: BiteColor { .macroCarbohydrates }
    /// Fat.
    public static var biteMacroFat: BiteColor { .macroFat }
}
