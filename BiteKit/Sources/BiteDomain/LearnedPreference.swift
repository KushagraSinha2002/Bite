import Foundation

/// Something Bite learned from the user's corrections, such as a usual portion.
///
/// Preferences outlive meals and never reference a meal or photo (PRD STO-4).
public struct LearnedPreference: Identifiable, Hashable, Sendable {
    /// What kind of habit a preference describes.
    ///
    /// Raw values are stored on disk; never rename a case without a schema migration.
    public enum Kind: String, Sendable, Codable, CaseIterable {
        /// A usual portion for a food.
        case portion
        /// A usual plate or bowl size.
        case plate
        /// A usual cup or glass size.
        case cup
        /// A usual coffee or tea order.
        case drinkOrder
    }

    /// Stable identity.
    public let id: UUID
    /// What kind of habit this is.
    public var kind: Kind
    /// What the preference applies to, for example a food name.
    public var key: String
    /// The learned value, for example "200 g".
    public var value: String
    /// How many times the preference was applied or confirmed.
    public var useCount: Int
    /// When the preference last changed.
    public var updatedAt: Date

    /// Creates a learned preference.
    public init(
        id: UUID = UUID(),
        kind: Kind,
        key: String,
        value: String,
        useCount: Int = 1,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.kind = kind
        self.key = key
        self.value = value
        self.useCount = max(useCount, 0)
        self.updatedAt = updatedAt
    }
}
