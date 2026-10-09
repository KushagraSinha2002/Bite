import Foundation

/// Reads and writes meals.
///
/// Features depend on this protocol, never on SwiftData. The live implementation is
/// `SwiftDataMealStore` in `BitePersistence`; tests and previews use fakes or an
/// in-memory store.
public protocol MealStoring: Sendable {
    /// Inserts or updates a meal by ``Meal/id``, bumping ``Meal/revision``.
    ///
    /// - Returns: The meal as saved, with its new revision and update time.
    @discardableResult
    func save(_ meal: Meal) async throws -> Meal

    /// Deletes a meal and then its photo files. Deleting a missing meal is not an error.
    func delete(mealID: Meal.ID) async throws

    /// The meals logged within `interval` (start inclusive, end exclusive), oldest first.
    func meals(in interval: DateInterval) async throws -> [Meal]

    /// The meals within `interval`, emitted now and again after every change.
    func mealUpdates(in interval: DateInterval) -> AsyncStream<[Meal]>
}
