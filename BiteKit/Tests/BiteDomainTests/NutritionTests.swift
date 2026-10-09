import BiteDomain
import Testing

struct NutritionTests {
    @Test func negativeValuesAreClampedToZero() {
        let nutrition = Nutrition(calories: -10, protein: -1, carbohydrates: -2, fat: -3)
        #expect(nutrition == .zero)
    }

    @Test func additionIsComponentWise() {
        let rice = Nutrition(calories: 200, protein: 4, carbohydrates: 45, fat: 0.5)
        let dal = Nutrition(calories: 150, protein: 9, carbohydrates: 20, fat: 4)
        #expect(rice + dal == Nutrition(calories: 350, protein: 13, carbohydrates: 65, fat: 4.5))
    }

    @Test func sumOfEmptySequenceIsZero() {
        #expect([Nutrition]().sum() == .zero)
    }

    @Test func sumAddsEveryElement() {
        let values = Array(repeating: Nutrition(calories: 100, protein: 1, carbohydrates: 2, fat: 3), count: 3)
        #expect(values.sum() == Nutrition(calories: 300, protein: 3, carbohydrates: 6, fat: 9))
    }
}
