import XCTest

final class ShellTests: XCTestCase {
    private let timeout: TimeInterval = 5

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testHomeShowsMascot() throws {
        let app = XCUIApplication.bite()
        app.launch()

        XCTAssertTrue(app.images["mascot"].waitForExistence(timeout: timeout))
    }

    @MainActor
    func testDiaryShowsEmptyState() throws {
        let app = XCUIApplication.bite()
        app.launch()

        app.tabBars.buttons["Diary"].tap()

        let emptyState = app.descendants(matching: .any)["diary-empty-state"]
        XCTAssertTrue(emptyState.waitForExistence(timeout: timeout))
    }

    @MainActor
    func testDiaryListsSeededMealsByDay() throws {
        let app = XCUIApplication.bite()
        app.launchArguments.append("-seed-sample-meals")
        app.launch()

        app.tabBars.buttons["Diary"].tap()

        XCTAssertTrue(app.staticTexts["Dal chawal"].waitForExistence(timeout: timeout))
        XCTAssertTrue(app.staticTexts["Unknown meal"].exists)
        XCTAssertTrue(app.staticTexts["Paneer tikka"].exists)

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Diary seeded"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testCaptureSheetOpensAndCloses() throws {
        let app = XCUIApplication.bite()
        app.launch()

        app.buttons["home-capture-photo"].tap()
        let close = app.buttons["capture-close"]
        XCTAssertTrue(close.waitForExistence(timeout: timeout))

        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: timeout))
        XCTAssertTrue(app.buttons["home-capture-photo"].exists)
    }
}
