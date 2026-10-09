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
    /// What one serving is, for example "20 g" or "1 katori". It never changes with
    /// ``amount``: 2 servings of "20 g" are 40 g.
    public var label: String

    /// Creates a portion.
    public init(amount: Double? = nil, unit: Unit = .serving, label: String = "") {
        self.amount = amount.map { max($0, 0) }
        self.unit = unit
        self.label = label
    }

    /// `count` servings of a pack whose one serving is `servingLabel`.
    public static func servings(_ count: Double, each servingLabel: String) -> Portion {
        Portion(amount: count, unit: .serving, label: servingLabel)
    }

    /// ``label`` without the "1.5 × 2 × " prefixes that builds 25 to 27 wrote, so meals
    /// saved then show what one serving is.
    public var baseLabel: String {
        label.trimmingCharacters(in: .whitespacesAndNewlines).replacing(/^(?:\S+ × )+/, with: "")
    }

    /// The portion multiplied by `factor`.
    ///
    /// A description-only portion counts as one serving of that description, so
    /// "one katori" scaled by 1.5 becomes 1.5 servings of "one katori".
    public func scaled(by factor: Double) -> Portion {
        let factor = factor.isFinite ? max(factor, 0) : 0
        guard factor != 1 else { return self }
        guard let amount else { return Portion(amount: factor, unit: .serving, label: label) }
        return Portion(amount: amount * factor, unit: unit, label: label)
    }
}
