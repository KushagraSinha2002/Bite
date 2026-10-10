import XCTest

/// End-to-end capture flows with the fake camera and fixed analysis answers
/// (`-ui-testing`, `-fake-barcode`, `-analysis-failure`).
final class CaptureFlowTests: XCTestCase {
    private let timeout: TimeInterval = 5
    /// The barcode the UI-testing product database knows (Parle-G).
    private let knownBarcode = "8901719134845"
    /// A valid barcode no database knows.
    private let unknownBarcode = "8900000000005"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Exit gate: capture, confirm, save, edit and delete

    @MainActor
    func testCaptureConfirmSaveEditAndDelete() throws {
        let app = XCUIApplication.bite()
        app.launch()

        app.buttons["home-capture-describe"].tap()
        let field = app.element("describe-field")
        XCTAssertTrue(field.waitForExistence(timeout: timeout))
        app.typeText("2 rotis and dal")
        app.buttons["describe-continue"].tap()

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        app.replaceText(in: app.textFields["editor-name"], with: "Roti dal")
        app.textFields["item-calories"].firstMatch.tap()
        app.typeText("240")
        save.tap()

        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains("Roti dal"))
        row.tap()

        XCTAssertTrue(app.staticTexts["detail-name"].waitForExistence(timeout: timeout))
        app.buttons["detail-edit"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        app.replaceText(in: app.textFields["editor-name"], with: "Roti dal sabzi")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: timeout))
        XCTAssertEqual(app.staticTexts["detail-name"].label, "Roti dal sabzi")

        app.buttons["detail-delete"].tap()
        let confirm = app.buttons["confirm-delete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: timeout))
        confirm.tap()

        XCTAssertTrue(app.staticTexts["Nothing logged today"].waitForExistence(timeout: timeout))
        XCTAssertFalse(app.staticTexts["Roti dal sabzi"].exists)
    }

    // MARK: Barcode and label

    @MainActor
    func testKnownBarcodeConfirmsThePackagedProduct() throws {
        let app = XCUIApplication.bite(["-fake-barcode", knownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.textFields["item-name-0"].value as? String, "Parle-G Biscuit")
        XCTAssertTrue(app.staticTexts["Open Food Facts"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["You"].exists, "Showing rounded values must not count as an edit")

        app.buttons["editor-save"].tap()
        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains("Parle-G Biscuit"))
    }

    @MainActor
    func testUnknownBarcodeLeadsToTheLabel() throws {
        let app = XCUIApplication.bite(["-fake-barcode", unknownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.element("capture-failure").waitForExistence(timeout: timeout))
        app.buttons["failure-action-scanLabel"].tap()

        let shutter = app.buttons["capture-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))
        shutter.tap()

        try confirmLabelledItem(in: app, named: "Mystery biscuits")
    }

    @MainActor
    func testLabelModeReadsThePack() throws {
        let app = XCUIApplication.bite()
        app.launch()

        app.buttons["home-capture-photo"].tap()
        let labelMode = app.buttons["capture-mode-label"]
        XCTAssertTrue(labelMode.waitForExistence(timeout: timeout))
        labelMode.tap()
        app.buttons["capture-shutter"].tap()

        try confirmLabelledItem(in: app, named: "Glucose biscuits")
    }

    // MARK: Failures

    @MainActor
    func testUnreadablePhotoActions() throws {
        let app = XCUIApplication.bite(["-analysis-failure", "imageUnreadable"])
        app.launch()

        app.buttons["home-capture-photo"].tap()
        let shutter = app.buttons["capture-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))
        shutter.tap()

        let failure = app.element("capture-failure")
        XCTAssertTrue(failure.waitForExistence(timeout: timeout))
        for action in ["retake", "chooseAnotherPhoto", "describeMeal", "saveAsUnknown"] {
            XCTAssertTrue(app.buttons["failure-action-\(action)"].exists, action)
        }

        app.buttons["failure-action-retake"].tap()
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))

        shutter.tap()
        XCTAssertTrue(failure.waitForExistence(timeout: timeout))
        app.buttons["failure-action-describeMeal"].tap()
        XCTAssertTrue(app.element("describe-field").waitForExistence(timeout: timeout))
    }

    @MainActor
    func testOfflineBarcodeOffersLabelAndManualValues() throws {
        let app = XCUIApplication.bite(["-fake-barcode", knownBarcode, "-analysis-failure", "offline"])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.element("capture-failure").waitForExistence(timeout: timeout))
        XCTAssertTrue(app.buttons["failure-action-scanLabel"].exists)
        app.buttons["failure-action-enterValues"].tap()

        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertTrue(app.textFields["item-name-0"].exists)
    }

    @MainActor
    func testSavingAnUnknownMeal() throws {
        let app = XCUIApplication.bite(["-analysis-failure", "noFoodDetected"])
        app.launch()

        app.buttons["home-capture-photo"].tap()
        let shutter = app.buttons["capture-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))
        shutter.tap()
        let saveAsUnknown = app.buttons["failure-action-saveAsUnknown"]
        XCTAssertTrue(saveAsUnknown.waitForExistence(timeout: timeout))
        saveAsUnknown.tap()

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        XCTAssertTrue(save.isEnabled)
        save.tap()

        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains("Unknown meal"))
    }

    // MARK: Discard and recovery

    @MainActor
    func testDiscardingAsksFirstAndLeavesNothing() throws {
        let app = XCUIApplication.bite()
        app.launch()

        try openDescribedMeal(in: app, text: "masala dosa")
        app.replaceText(in: app.textFields["editor-name"], with: "Dosa")
        app.buttons["editor-discard"].tap()

        let discard = app.buttons["Discard Meal"]
        XCTAssertTrue(discard.waitForExistence(timeout: timeout))
        discard.tap()

        XCTAssertTrue(app.buttons["editor-save"].waitForNonExistence(timeout: timeout))
        XCTAssertTrue(app.staticTexts["Nothing logged today"].exists)
    }

    @MainActor
    func testUnsavedMealIsOfferedAfterRelaunch() throws {
        let app = XCUIApplication.bite()
        app.launch()

        try openDescribedMeal(in: app, text: "upma and coffee")
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.terminate()

        app.launchArguments.append("-restore-draft")
        app.launch()
        let banner = app.element("recovery-banner")
        XCTAssertTrue(banner.waitForExistence(timeout: timeout))
        app.buttons["recovery-continue"].tap()

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: timeout))
        XCTAssertFalse(banner.exists)
        XCTAssertTrue(app.newestTodayMeal().waitForExistence(timeout: timeout))
    }

    // MARK: Repeat timing (exit gate: under 15 seconds)

    @MainActor
    func testRepeatMealConfirmsQuickly() throws {
        let app = XCUIApplication.bite(["-seed-sample-meals"])
        app.launch()
        let card = app.buttons["repeat-card-0"]
        XCTAssertTrue(card.waitForExistence(timeout: timeout))

        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTClockMetric()], options: options) {
            let start = Date.now
            card.tap()
            let save = app.buttons["editor-save"]
            XCTAssertTrue(save.waitForExistence(timeout: timeout))
            save.tap()
            XCTAssertTrue(save.waitForNonExistence(timeout: timeout))
            XCTAssertLessThan(Date.now.timeIntervalSince(start), 15)
        }
    }

    @MainActor
    func testDescribeKeyboardClosesOnTapOutsideAndReturn() throws {
        let app = XCUIApplication.bite()
        app.launch()

        app.buttons["home-capture-describe"].tap()
        let field = app.element("describe-field")
        XCTAssertTrue(field.waitForExistence(timeout: timeout))
        XCTAssertTrue(app.buttons["describe-microphone"].exists)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: timeout))

        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: -40)).tap()
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: timeout))

        field.tap()
        XCTAssertTrue(keyboard.waitForExistence(timeout: timeout))
        app.typeText("dal\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: timeout))
        XCTAssertEqual(field.value as? String, "dal")
        XCTAssertTrue(app.buttons["describe-continue"].isEnabled)
    }

    @MainActor
    func testPortionDoneAppliesTheWheelsStartingAmount() throws {
        let app = XCUIApplication.bite()
        app.launch()

        try openDescribedMeal(in: app, text: "pav bhaji")
        let portion = app.buttons["item-portion-0"]
        XCTAssertTrue(portion.waitForExistence(timeout: timeout))
        XCTAssertEqual(portion.value as? String ?? "", "")
        portion.tap()
        let done = app.buttons["portion-done"]
        XCTAssertTrue(done.waitForExistence(timeout: timeout))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: timeout))
        XCTAssertEqual(portion.value as? String, "1 serving")
    }

    // MARK: Steps

    @MainActor
    private func openDescribedMeal(in app: XCUIApplication, text: String) throws {
        app.buttons["home-capture-describe"].tap()
        XCTAssertTrue(app.element("describe-field").waitForExistence(timeout: timeout))
        app.typeText(text)
        app.buttons["describe-continue"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
    }

    /// Names the meal and the item read from the label, checks where its values came from
    /// and saves it.
    @MainActor
    private func confirmLabelledItem(in app: XCUIApplication, named name: String) throws {
        let itemName = app.textFields["item-name-0"]
        XCTAssertTrue(itemName.waitForExistence(timeout: timeout))
        XCTAssertTrue(app.staticTexts["From label"].firstMatch.exists)
        app.replaceText(in: app.textFields["editor-name"], with: name)
        itemName.tap()
        app.typeText(name)
        app.buttons["editor-save"].tap()
        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains(name))
    }
}

extension XCUIApplication {
    /// The app in UI-testing mode with extra launch arguments.
    @MainActor
    static func bite(_ arguments: [String]) -> XCUIApplication {
        let app = bite()
        app.launchArguments += arguments
        return app
    }

    /// Home's row for the newest meal today. On small screens such as iPhone SE the row
    /// starts below the fold, and `List` only creates rows on screen, so this scrolls to it.
    @MainActor
    func newestTodayMeal() -> XCUIElement {
        let row = buttons["today-meal-0"]
        guard !row.waitForExistence(timeout: 3) else { return row }
        for _ in 0..<4 where !row.exists {
            collectionViews.firstMatch.swipeUp()
        }
        return row
    }

    /// Any element with `identifier`, whatever its type.
    @MainActor
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }

    /// Clears a text field and types `text`.
    @MainActor
    func replaceText(in field: XCUIElement, with text: String) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let current = field.value as? String ?? ""
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2))
        typeText(text)
    }
}
