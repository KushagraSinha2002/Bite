import BiteDomain
import Foundation
import Testing

struct MealDayTests {
    private func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: identifier))
        return calendar
    }

    private func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0)
        throws -> Date
    {
        try #require(
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        )
    }

    @Test func mealsAroundMidnightLandOnDifferentDays() throws {
        let calendar = try calendar("Asia/Kolkata")
        let lateNight = Meal(loggedAt: try date(calendar, 2026, 10, 8, 23, 59), name: "Late snack")
        let earlyMorning = Meal(loggedAt: try date(calendar, 2026, 10, 9, 0, 1), name: "Midnight chai")

        let days = MealDay.group([lateNight, earlyMorning], calendar: calendar)

        #expect(days.count == 2)
        #expect(days.first?.meals == [earlyMorning])
        #expect(days.last?.meals == [lateNight])
    }

    @Test func daysAreNewestFirstAndMealsOldestFirst() throws {
        let calendar = try calendar("Asia/Kolkata")
        let breakfast = Meal(loggedAt: try date(calendar, 2026, 10, 9, 8), name: "Poha")
        let lunch = Meal(loggedAt: try date(calendar, 2026, 10, 9, 13), name: "Thali")
        let yesterday = Meal(loggedAt: try date(calendar, 2026, 10, 8, 20), name: "Khichdi")

        let days = MealDay.group([lunch, yesterday, breakfast], calendar: calendar)

        #expect(days.map { $0.meals.map(\.name) } == [["Poha", "Thali"], ["Khichdi"]])
    }

    @Test func groupingDependsOnTimeZone() throws {
        let kolkata = try calendar("Asia/Kolkata")
        let losAngeles = try calendar("America/Los_Angeles")
        let first = Meal(loggedAt: try date(kolkata, 2026, 10, 9, 9))
        let second = Meal(loggedAt: try date(kolkata, 2026, 10, 9, 15))

        #expect(MealDay.group([first, second], calendar: kolkata).count == 1)
        #expect(MealDay.group([first, second], calendar: losAngeles).count == 2)
    }

    @Test func intervalHandlesDaylightSavingDay() throws {
        let calendar = try calendar("America/Los_Angeles")
        let interval = MealDay.interval(containing: try date(calendar, 2026, 11, 1, 12), calendar: calendar)
        #expect(interval.duration == 25 * 3600)
        #expect(interval.start == calendar.startOfDay(for: interval.start))
    }

    @Test func totalNutritionSumsMeals() throws {
        let calendar = try calendar("Asia/Kolkata")
        let interval = MealDay.interval(containing: try date(calendar, 2026, 10, 9, 12), calendar: calendar)
        let meals = [
            Meal(items: [MealItem(name: "A", nutrition: Nutrition(calories: 100, protein: 5))]),
            Meal(items: [MealItem(name: "B", nutrition: Nutrition(calories: 250, fat: 10))]),
        ]
        #expect(
            MealDay(interval: interval, meals: meals).totalNutrition == Nutrition(calories: 350, protein: 5, fat: 10)
        )
    }

    @Test func emptyInputHasNoDays() throws {
        #expect(MealDay.group([], calendar: try calendar("UTC")).isEmpty)
    }
}
