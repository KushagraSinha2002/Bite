import XCTest

final class LaunchTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunches() throws {
        let app = XCUIApplication.bite()
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// NFR-6 baseline: cold launch time.
    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication.bite().launch()
        }
    }
}

extension XCUIApplication {
    /// The app in UI-testing mode: empty in-memory store, no ambient animations.
    @MainActor
    static func bite() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        return app
    }
}
