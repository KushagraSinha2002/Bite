import Foundation
import Observation

/// User settings stored in `UserDefaults`.
///
/// Health sync is off until the user opts in (PRD HK-1). The privacy manifest declares
/// UserDefaults with reason `CA92.1` (app-only access).
@Observable
final class AppPreferences {
    enum Key: String, CaseIterable {
        case firstScanCompleted
        case hideCalories
        case healthSyncEnabled
        case reduceBiteAnimations
    }

    /// Whether the user has finished their first scan (PRD STO-5).
    var firstScanCompleted: Bool {
        didSet { defaults.set(firstScanCompleted, forKey: Key.firstScanCompleted.rawValue) }
    }

    /// Hide calorie numbers everywhere (PRD MIN-1).
    var hideCalories: Bool {
        didSet { defaults.set(hideCalories, forKey: Key.hideCalories.rawValue) }
    }

    /// Write meals to Apple Health (PRD HK-1). Off by default.
    var healthSyncEnabled: Bool {
        didSet { defaults.set(healthSyncEnabled, forKey: Key.healthSyncEnabled.rawValue) }
    }

    /// Turn off Bite's ambient motion, in addition to the system Reduce Motion setting.
    var reduceBiteAnimations: Bool {
        didSet { defaults.set(reduceBiteAnimations, forKey: Key.reduceBiteAnimations.rawValue) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        firstScanCompleted = defaults.bool(forKey: Key.firstScanCompleted.rawValue)
        hideCalories = defaults.bool(forKey: Key.hideCalories.rawValue)
        healthSyncEnabled = defaults.bool(forKey: Key.healthSyncEnabled.rawValue)
        reduceBiteAnimations = defaults.bool(forKey: Key.reduceBiteAnimations.rawValue)
    }
}
