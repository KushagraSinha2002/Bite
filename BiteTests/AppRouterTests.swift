import BiteDomain
import Foundation
import Testing

@testable import Bite

struct AppRouterTests {
    @Test func startsOnHomeWithEmptyStacksAndNoSheet() {
        let router = AppRouter()
        #expect(router.selectedTab == .home)
        #expect(router.homePath.isEmpty)
        #expect(router.diaryPath.isEmpty)
        #expect(router.sheet == nil)
    }

    @Test func showSelectsTabAndPushesOntoItsStack() {
        let router = AppRouter()
        let mealID = UUID()

        router.show(.meal(mealID), in: .diary)

        #expect(router.selectedTab == .diary)
        #expect(router.diaryPath == [.meal(mealID)])
        #expect(router.homePath.isEmpty)
    }

    @Test func popToRootClearsOnlyThatTab() {
        let router = AppRouter()
        router.show(.meal(UUID()), in: .home)
        router.show(.meal(UUID()), in: .diary)

        router.popToRoot(.diary)

        #expect(router.diaryPath.isEmpty)
        #expect(router.homePath.count == 1)
    }

    @Test func presentAndDismissSheet() {
        let router = AppRouter()
        router.present(.capture(.barcode))
        #expect(router.sheet == .capture(.barcode))
        router.dismissSheet()
        #expect(router.sheet == nil)
    }

    @Test func sheetsForDifferentMealsHaveDifferentIdentities() {
        let first = MealDraft(meal: Meal(source: .text))
        let second = MealDraft(meal: Meal(source: .text))
        let mealID = UUID()

        #expect(AppSheet.confirm(first).id != AppSheet.confirm(second).id)
        #expect(AppSheet.edit(mealID).id == AppSheet.edit(mealID).id)
        #expect(AppSheet.edit(mealID).id != AppSheet.capture(.photo).id)
    }

    @Test func countsLoggedMeals() {
        let router = AppRouter()
        router.mealLogged()
        router.mealLogged()
        #expect(router.loggedMeals == 2)
    }
}
