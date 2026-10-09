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
    /// A human description of the whole portion, for example "about one medium bowl".
    /// Anything that changes ``amount`` must keep it describing the whole portion.
    public var label: String

    /// Creates a portion.
    public init(amount: Double? = nil, unit: Unit = .serving, label: String = "") {
        self.amount = amount.map { max($0, 0) }
        self.unit = unit
        self.label = label
    }

    /// `count` servings of a pack whose one serving is `servingLabel`, labelled
    /// "2 × 20 g" when there is more or less than one.
    public static func servings(_ count: Double, each servingLabel: String) -> Portion {
        Portion(amount: count, unit: .serving, label: multiplied(servingLabel, by: count))
    }

    /// The portion multiplied by `factor`.
    ///
    /// A description-only portion counts as one serving of that description, so
    /// "one katori" scaled by 1.5 becomes 1.5 servings of "1.5 × one katori".
    public func scaled(by factor: Double) -> Portion {
        let factor = factor.isFinite ? max(factor, 0) : 0
        guard factor != 1 else { return self }
        let label = Self.multiplied(label, by: factor)
        guard let amount else { return Portion(amount: factor, unit: .serving, label: label) }
        return Portion(amount: amount * factor, unit: unit, label: label)
    }

    /// "2 × 20 g" scaled by 1.5 is "3 × 20 g", never "1.5 × 2 × 20 g".
    private static func multiplied(_ label: String, by factor: Double) -> String {
        guard !label.isEmpty, factor != 1 else { return label }
        var base = label
        var total = factor
        if let match = label.wholeMatch(of: /(\S+) × (.+)/),
            let existing = try? Double(String(match.output.1), format: .number)
        {
            base = String(match.output.2)
            total *= existing
        }
        guard total != 1 else { return base }
        return "\(total.formatted(.number.precision(.fractionLength(0...2)))) × \(base)"
    }
}
