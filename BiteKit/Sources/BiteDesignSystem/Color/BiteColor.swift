import SwiftUI

/// A Bite color token: one sRGB value for light mode and one for dark mode.
///
/// Tokens are defined in code rather than in an asset catalog so their contrast can be
/// unit-tested. Use them through the `ShapeStyle` statics, for example
/// `.foregroundStyle(.biteTextPrimary)`.
public nonisolated struct BiteColor: ShapeStyle, Hashable, Sendable {
    /// The color in light mode.
    public let light: RGB
    /// The color in dark mode.
    public let dark: RGB

    /// Creates a token from two 24-bit hex values, for example `0xC84616`.
    public init(light: UInt32, dark: UInt32) {
        self.light = RGB(hex: light)
        self.dark = RGB(hex: dark)
    }

    /// The value for a color scheme.
    public func rgb(for colorScheme: ColorScheme) -> RGB {
        colorScheme == .dark ? dark : light
    }

    /// Resolves to the light or dark value for the current color scheme.
    public func resolve(in environment: EnvironmentValues) -> Color {
        rgb(for: environment.colorScheme).color
    }
}

extension BiteColor {
    /// An opaque sRGB color with components in `0...1`.
    public nonisolated struct RGB: Hashable, Sendable {
        /// Red component.
        public let red: Double
        /// Green component.
        public let green: Double
        /// Blue component.
        public let blue: Double

        /// Creates a color from a 24-bit hex value, for example `0xC84616`.
        public init(hex: UInt32) {
            red = Double((hex >> 16) & 0xFF) / 255
            green = Double((hex >> 8) & 0xFF) / 255
            blue = Double(hex & 0xFF) / 255
        }

        /// The SwiftUI color.
        public var color: Color {
            Color(.sRGB, red: red, green: green, blue: blue)
        }

        /// WCAG 2.x relative luminance, from 0 (black) to 1 (white).
        public var relativeLuminance: Double {
            func linear(_ component: Double) -> Double {
                component <= 0.040_45 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }

        /// WCAG 2.x contrast ratio between two colors, from 1 to 21.
        public static func contrastRatio(_ first: RGB, _ second: RGB) -> Double {
            let lighter = max(first.relativeLuminance, second.relativeLuminance)
            let darker = min(first.relativeLuminance, second.relativeLuminance)
            return (lighter + 0.05) / (darker + 0.05)
        }
    }
}
