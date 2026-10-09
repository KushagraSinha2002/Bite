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
}
