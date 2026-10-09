import BiteDesignSystem
import SwiftUI
import Testing

nonisolated struct ContrastTests {
    nonisolated struct Pair: CustomTestStringConvertible, Sendable {
        let foreground: String
        let background: String
        let foregroundColor: BiteColor
        let backgroundColor: BiteColor

        var testDescription: String {
            "\(foreground) on \(background)"
        }
    }

    static let neutralSurfaces: [(String, BiteColor)] = [
        ("background", .background),
        ("surface", .surface),
        ("surfaceMuted", .surfaceMuted),
        ("brandSoft", .brandSoft),
    ]

    static let accentSurfaces: [(String, BiteColor)] = [
        ("background", .background),
        ("surface", .surface),
    ]

    static let textColors: [(String, BiteColor)] = [
        ("textPrimary", .textPrimary),
        ("textSecondary", .textSecondary),
    ]

    static let accentTextColors: [(String, BiteColor)] = [
        ("brandOrangeStrong", .brandOrangeStrong),
        ("plum", .plum),
        ("sage", .sage),
        ("macroCalories", .macroCalories),
        ("macroProtein", .macroProtein),
        ("macroCarbohydrates", .macroCarbohydrates),
        ("macroFat", .macroFat),
    ]

    static var pairs: [Pair] {
        func combine(_ foregrounds: [(String, BiteColor)], _ backgrounds: [(String, BiteColor)]) -> [Pair] {
            foregrounds.flatMap { foreground in
                backgrounds.map { background in
                    Pair(
                        foreground: foreground.0,
                        background: background.0,
                        foregroundColor: foreground.1,
                        backgroundColor: background.1
                    )
                }
            }
        }
        return combine(textColors, neutralSurfaces)
            + combine(accentTextColors, accentSurfaces)
            + combine([("textOnBrand", .textOnBrand)], [("brandOrangeStrong", .brandOrangeStrong)])
    }

    @Test(arguments: pairs, [ColorScheme.light, .dark])
    func textMeetsWCAGAA(pair: Pair, scheme: ColorScheme) {
        let ratio = BiteColor.RGB.contrastRatio(
            pair.foregroundColor.rgb(for: scheme),
            pair.backgroundColor.rgb(for: scheme)
        )
        #expect(ratio >= 4.5, "\(pair.testDescription) in \(scheme) is \(ratio):1")
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func whiteMeetsWCAGAAOnProminentFill(scheme: ColorScheme) {
        let white = BiteColor.RGB(hex: 0xFFFFFF)
        let ratio = BiteColor.RGB.contrastRatio(white, BiteColor.prominentFill.rgb(for: scheme))
        #expect(ratio >= 4.5, "white on prominentFill in \(scheme) is \(ratio):1")
    }

    @Test func contrastRatioMatchesKnownValues() {
        let black = BiteColor.RGB(hex: 0x000000)
        let white = BiteColor.RGB(hex: 0xFFFFFF)
        #expect(abs(BiteColor.RGB.contrastRatio(black, white) - 21) < 0.001)
        #expect(BiteColor.RGB.contrastRatio(white, white) == 1)
    }

    @Test func whiteOnBrandOrangeFailsWhichIsWhyItIsDecorative() {
        let ratio = BiteColor.RGB.contrastRatio(BiteColor.textOnBrand.light, BiteColor.brandOrange.light)
        #expect(ratio < 4.5)
    }

    @Test func hexIsDecodedPerChannel() {
        let rgb = BiteColor.RGB(hex: 0xFF8000)
        #expect(rgb.red == 1)
        #expect(abs(rgb.green - 128.0 / 255) < 0.0001)
        #expect(rgb.blue == 0)
    }
}
