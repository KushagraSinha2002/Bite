import Foundation
import Testing

@testable import BiteDesignSystem

struct NumberFieldParsingTests {
    private let english = Locale(identifier: "en_US")
    private let german = Locale(identifier: "de_DE")

    @Test func readsTheLocaleDecimalSeparator() {
        #expect(NumberFieldParsing.value(from: "12.5", locale: english, range: 0...100) == 12.5)
        #expect(NumberFieldParsing.value(from: "12,5", locale: german, range: 0...100) == 12.5)
    }

    @Test func emptyOrUnreadableTextIsNoValue() {
        #expect(NumberFieldParsing.value(from: "", locale: english, range: 0...100) == nil)
        #expect(NumberFieldParsing.value(from: "   ", locale: english, range: 0...100) == nil)
        #expect(NumberFieldParsing.value(from: "abc", locale: english, range: 0...100) == nil)
    }

    @Test func zeroIsAValue() {
        #expect(NumberFieldParsing.value(from: "0", locale: english, range: 0...100) == 0)
    }

    @Test func clampsToTheRange() {
        #expect(NumberFieldParsing.value(from: "6000", locale: english, range: 0...5000) == 5000)
        #expect(NumberFieldParsing.value(from: "-3", locale: english, range: 0...5000) == 0)
    }

    @Test func showingARoundedValueKeepsTheExactOne() {
        let shown = NumberFieldParsing.text(for: 67.2, locale: english, fractionDigits: 0)
        #expect(shown == "67")
        #expect(
            NumberFieldParsing.value(
                afterEditing: shown, current: 67.2, locale: english, range: 0...10_000, fractionDigits: 0)
                == 67.2)
        #expect(
            NumberFieldParsing.value(
                afterEditing: "1,8", current: 1.77, locale: german, range: 0...1_000, fractionDigits: 1)
                == 1.77)
    }

    @Test func typedTextReplacesTheValue() {
        #expect(
            NumberFieldParsing.value(
                afterEditing: "70", current: 67.2, locale: english, range: 0...10_000, fractionDigits: 0)
                == 70)
        #expect(
            NumberFieldParsing.value(
                afterEditing: "", current: 67.2, locale: english, range: 0...10_000, fractionDigits: 0)
                == nil)
    }
}
