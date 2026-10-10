import BiteDomain
import Testing

@testable import BiteServices

struct EnergyTests {
    @Test func kcalWinsWhenItAgreesWithTheMacros() {
        let calories = Energy.calories(kcal: 448, kilojoules: 1874, protein: 7, carbohydrates: 78.4, fat: 11.8)
        #expect(calories == 448)
    }

    @Test func kilojoulesWinWhenKcalDisagreesWithTheMacros() throws {
        let calories = try #require(
            Energy.calories(kcal: 177, kilojoules: 454, protein: 0, carbohydrates: 20, fat: 2))
        #expect(abs(calories - 108.5) < 0.1)
    }

    /// Ching's Schezwan Chutney: 20 g is too small for the macros to tell 35.4 kcal from
    /// 90.8 kJ (21.7 kcal), so the serving follows the per-100 g choice.
    @Test func aServingFollowsTheFigureChosenPer100() throws {
        let calories = try #require(
            Energy.calories(kcal: 35.4, kilojoules: 90.8, protein: 0, carbohydrates: 4, fat: 0.4, expected: 21.7))
        #expect(abs(calories - 21.7) < 0.1)
    }

    @Test func kcalStillWinsWhenBothAgreeWithTheExpectedFigure() {
        let calories = Energy.calories(
            kcal: 154, kilojoules: 646, protein: 2.1, carbohydrates: 19, fat: 7.5, expected: 154.2)
        #expect(calories == 154)
    }

    @Test func oneFigureIsUsedWhateverIsExpected() {
        let calories = Energy.calories(
            kcal: 35.4, kilojoules: nil, protein: 0, carbohydrates: 4, fat: 0.4, expected: 21.7)
        #expect(calories == 35.4)
    }
}
