import Foundation

/// Reads and writes favourites (saved meals).
public protocol SavedMealStoring: Sendable {
    /// Inserts or updates a saved meal by ``SavedMeal/id``.
    @discardableResult
    func save(_ savedMeal: SavedMeal) async throws -> SavedMeal

    /// Deletes a saved meal. Deleting a missing one is not an error.
    func delete(savedMealID: SavedMeal.ID) async throws

    /// Every saved meal, alphabetically by name.
    func savedMeals() async throws -> [SavedMeal]

    /// Every saved meal, emitted now and again after every change.
    func savedMealUpdates() -> AsyncStream<[SavedMeal]>
}

/// A draft kept for recovery, with the time it was stored.
public struct StoredDraft: Hashable, Sendable {
    /// How long a stored draft is offered for recovery.
    public static let recoveryWindow: TimeInterval = 24 * 3600

    /// The unsaved meal.
    public var draft: MealDraft
    /// When it was stored.
    public var savedAt: Date

    /// Creates a stored draft.
    public init(draft: MealDraft, savedAt: Date) {
        self.draft = draft
        self.savedAt = savedAt
    }

    /// Whether the draft is recent enough to offer: stored within the last 24 hours.
    public func isRecoverable(now: Date) -> Bool {
        let age = now.timeIntervalSince(savedAt)
        return age >= 0 && age < Self.recoveryWindow
    }
}

/// Keeps at most one unsaved draft so it survives the app being killed.
public protocol DraftStoring: Sendable {
    /// Replaces the stored draft with `draft`.
    func saveDraft(_ draft: MealDraft) async throws

    /// The stored draft, if any.
    func loadDraft() async throws -> StoredDraft?

    /// Removes the stored draft and its photo data. Clearing when nothing is stored is not an error.
    func clearDraft() async throws
}
