import Foundation

/// Process arguments that change how the app starts. UI tests pass these through
/// `XCUIApplication.launchArguments`.
enum LaunchArgument {
    /// Start with an empty in-memory store, fresh preferences and no ambient animations.
    static let uiTesting = "-ui-testing"
    /// With ``uiTesting``: seed the in-memory store with sample meals.
    static let seedSampleMeals = "-seed-sample-meals"

    /// Whether the app was launched with `argument`.
    static func isPresent(_ argument: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(argument)
    }
}
