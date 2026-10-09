import Foundation

/// How sure Bite is about an estimate, from 0 (no idea) to 1 (certain).
///
/// The UI shows the ``level`` rather than raw numbers. Low overall confidence requires
/// an explicit confirmation before saving (PRD CON-2).
public struct Confidence: Hashable, Sendable, Codable, Comparable {
    /// A coarse bucket used for UI and save rules.
    public enum Level: String, Sendable, Codable, CaseIterable {
        /// Below ``Confidence/mediumThreshold``.
        case low
        /// From ``Confidence/mediumThreshold`` up to ``Confidence/highThreshold``.
        case medium
        /// At or above ``Confidence/highThreshold``.
        case high
    }

    /// Values at or above this are at least ``Level/medium``.
    public static let mediumThreshold = 0.5
    /// Values at or above this are ``Level/high``.
    public static let highThreshold = 0.8

    /// The confidence value, always within `0...1`.
    public let value: Double

    /// Creates a confidence value, clamping it to `0...1`. `NaN` becomes 0.
    public init(_ value: Double) {
        self.value = value.isNaN ? 0 : min(max(value, 0), 1)
    }

    /// The bucket this value falls into.
    public var level: Level {
        switch value {
        case Self.highThreshold...: .high
        case Self.mediumThreshold...: .medium
        default: .low
        }
    }

    /// Orders confidence values by ``value``.
    public static func < (lhs: Confidence, rhs: Confidence) -> Bool {
        lhs.value < rhs.value
    }
}
