import Foundation

/// How much of an item was eaten.
///
/// Grams or millilitres are shown only at high confidence; otherwise Bite uses a natural
/// description such as "about one medium bowl" (PRD REC-6).
public struct Portion: Hashable, Sendable, Codable {
    /// The unit of ``Portion/amount``.
    ///
    /// Raw values are stored on disk; never rename a case without a schema migration.
    public enum Unit: String, Sendable, Codable, CaseIterable {
        /// Weight in grams.
        case gram
        /// Volume in millilitres.
        case milliliter
        /// A count of servings (bowls, cups, pieces).
        case serving
    }

    /// The quantity in ``unit``, or `nil` when only a natural description is known.
    public var amount: Double?
    /// The unit of ``amount``.
    public var unit: Unit
    /// A human description, for example "about one medium bowl".
    public var label: String

    /// Creates a portion.
    public init(amount: Double? = nil, unit: Unit = .serving, label: String = "") {
        self.amount = amount.map { max($0, 0) }
        self.unit = unit
        self.label = label
    }

    /// The portion multiplied by `factor`.
    ///
    /// A description-only portion counts as one serving of that description, so
    /// "one katori" scaled by 1.5 becomes 1.5 servings of "one katori".
    public func scaled(by factor: Double) -> Portion {
        let factor = factor.isFinite ? max(factor, 0) : 0
        guard let amount else {
            return factor == 1 ? self : Portion(amount: factor, unit: .serving, label: label)
        }
        return Portion(amount: amount * factor, unit: unit, label: label)
    }
}
