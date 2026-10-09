import Foundation
import Testing

@testable import Bite

struct AppPreferencesTests {
    private let suiteName = "AppPreferencesTests-\(UUID().uuidString)"

    private func makeDefaults() throws -> UserDefaults {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test func defaultsAreAllOffIncludingHealthSync() throws {
        let preferences = AppPreferences(defaults: try makeDefaults())
        #expect(!preferences.firstScanCompleted)
        #expect(!preferences.hideCalories)
        #expect(!preferences.healthSyncEnabled)
        #expect(!preferences.reduceBiteAnimations)
    }

    @Test func changesPersistAcrossInstances() throws {
        let defaults = try makeDefaults()
        let preferences = AppPreferences(defaults: defaults)
        preferences.hideCalories = true
        preferences.healthSyncEnabled = true

        let reloaded = AppPreferences(defaults: defaults)
        #expect(reloaded.hideCalories)
        #expect(reloaded.healthSyncEnabled)
        #expect(!reloaded.firstScanCompleted)
    }

    @Test func uiTestingDependenciesDisableAmbientAnimation() throws {
        #expect(try AppDependencies.uiTesting(seedSampleMeals: false).preferences.reduceBiteAnimations)
    }
}
