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
        // Xcode Cloud's simulators have run single flows here past the test plan's 3 minutes.
        executionTimeAllowance = 360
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

        try openDescribedMeal(in: app, text: "mystery stew")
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

    // MARK: Phase 1 checklist, Part B

    /// B4: a product no database knows, logged by typing its values.
    @MainActor
    func testNotFoundBarcodeTakesTypedValues() throws {
        let app = XCUIApplication.bite(["-fake-barcode", unknownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        let enterValues = app.buttons["failure-action-enterValues"]
        XCTAssertTrue(enterValues.waitForExistence(timeout: timeout))
        enterValues.tap()

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        app.textFields["item-name-0"].tap()
        app.typeText("Local chikki")
        for (field, value) in [("calories", "250"), ("protein", "6"), ("carbohydrates", "30"), ("fat", "12")] {
            app.textFields["item-\(field)"].firstMatch.tap()
            app.typeText(value)
        }
        XCTAssertEqual(app.fieldValue("item-calories"), "250")
        save.tap()

        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains("Local chikki"), row.label)
        XCTAssertTrue(row.label.contains("250"), row.label)
    }

    /// B5: a pack's values follow the wheel in servings and in grams.
    @MainActor
    func testPackPortionScalesWithServingsAndGrams() throws {
        let app = XCUIApplication.bite(["-fake-barcode", knownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.fieldValue("item-calories"), "67")

        app.buttons["item-portion-0"].tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: timeout))
        wheel.adjust(toPickerWheelValue: "2 servings")
        XCTAssertTrue(app.waitForFieldValue("item-calories", "134"))

        app.segmentedControls.buttons["Grams"].tap()
        XCTAssertTrue(app.waitForFieldValue("item-calories", "67"))
        wheel.adjust(toPickerWheelValue: "30 g")
        XCTAssertTrue(app.waitForFieldValue("item-calories", "134"))

        app.buttons["portion-done"].tap()
        XCTAssertTrue(app.buttons["portion-done"].waitForNonExistence(timeout: timeout))
        XCTAssertEqual(app.buttons["item-portion-0"].value as? String, "30 g")
    }

    /// B6: editing a saved pack's portion updates its values; deleting it empties Home and the Diary.
    @MainActor
    func testEditingAPackPortionUpdatesTheSavedMeal() throws {
        let app = XCUIApplication.bite(["-fake-barcode", knownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        save.tap()
        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()

        XCTAssertTrue(app.staticTexts["detail-name"].waitForExistence(timeout: timeout))
        app.buttons["detail-edit"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        app.buttons["item-portion-0"].tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: timeout))
        wheel.adjust(toPickerWheelValue: "2 servings")
        app.buttons["portion-done"].tap()
        XCTAssertTrue(app.waitForFieldValue("item-calories", "134"))
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: timeout))
        let doubled = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "134")).firstMatch
        XCTAssertTrue(doubled.waitForExistence(timeout: timeout))

        app.buttons["detail-delete"].tap()
        let confirm = app.buttons["confirm-delete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: timeout))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Nothing logged today"].waitForExistence(timeout: timeout))
        app.showTab("Diary")
        XCTAssertTrue(app.element("diary-empty-state").waitForExistence(timeout: timeout))
    }

    /// B8: offline, a product logged before comes back from history with its values.
    @MainActor
    func testOfflineKnownProductComesFromHistory() throws {
        let app = XCUIApplication.bite(["-offline", "-seed-scanned-product", "-fake-barcode", knownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertFalse(app.element("capture-failure").exists)
        XCTAssertEqual(app.textFields["item-name-0"].value as? String, "Parle-G Biscuit")
        XCTAssertEqual(app.fieldValue("item-calories"), "67")
    }

    /// B8: offline, a new product says why it can't be found and offers the label or typing.
    @MainActor
    func testOfflineUnknownProductExplainsItself() throws {
        let app = XCUIApplication.bite(["-offline", "-fake-barcode", unknownBarcode])
        app.launch()

        app.buttons["home-capture-barcode"].tap()
        XCTAssertTrue(app.element("capture-failure").waitForExistence(timeout: timeout))
        let offline = NSPredicate(format: "label BEGINSWITH %@", "You're offline")
        let message = app.staticTexts.containing(offline).firstMatch
        XCTAssertTrue(message.exists)
        XCTAssertTrue(app.buttons["failure-action-scanLabel"].exists)
        XCTAssertTrue(app.buttons["failure-action-enterValues"].exists)
    }

    /// B9: a dictated meal becomes one item per food, with spoken quantities.
    @MainActor
    func testDictatedMealBecomesThreeItems() throws {
        let transcript = "two rotis, dal and a glass of lassi"
        let app = XCUIApplication.bite(["-fake-transcript", transcript])
        app.launch()

        app.buttons["home-capture-describe"].tap()
        let microphone = app.buttons["describe-microphone"]
        XCTAssertTrue(microphone.waitForExistence(timeout: timeout))
        microphone.tap()
        let stop = app.buttons["describe-stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: timeout))
        // The button's frame spans the whole dock with the waveform; the button is at its end.
        stop.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(microphone.waitForExistence(timeout: timeout))
        XCTAssertEqual(app.element("describe-field").value as? String, transcript)

        app.buttons["describe-continue"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.textFields["item-name-0"].value as? String, "Roti")
        XCTAssertEqual(app.textFields["item-name-1"].value as? String, "Dal")
        XCTAssertEqual(app.textFields["item-name-2"].value as? String, "Sweet lassi")
        XCTAssertEqual(app.buttons["item-portion-0"].value as? String, "About 2 servings (1 roti each)")
        XCTAssertTrue((app.buttons["item-portion-2"].value as? String ?? "").contains("glass"))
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

    /// Opens the tab named `name`. Scrolling Home on a small screen minimises the tab bar, so
    /// this scrolls back up first when the tab isn't shown.
    @MainActor
    func showTab(_ name: String) {
        let tab = tabBars.buttons[name]
        for _ in 0..<4 where !tab.waitForExistence(timeout: 2) {
            collectionViews.firstMatch.swipeDown()
        }
        tab.tap()
    }

    /// Any element with `identifier`, whatever its type.
    @MainActor
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }

    /// The number in the first field with `identifier`: "67" when it reads "67 kilocalories".
    @MainActor
    func fieldValue(_ identifier: String) -> String {
        let value = textFields[identifier].firstMatch.value as? String ?? ""
        return value.split(separator: " ").first.map(String.init) ?? ""
    }

    /// Waits for the first field with `identifier` to show the number `expected`, as values
    /// follow a wheel.
    @MainActor
    func waitForFieldValue(_ identifier: String, _ expected: String, timeout: TimeInterval = 5) -> Bool {
        let field = textFields[identifier].firstMatch
        let predicate = NSPredicate(format: "value == %@ OR value BEGINSWITH %@", expected, "\(expected) ")
        let match = XCTNSPredicateExpectation(predicate: predicate, object: field)
        return XCTWaiter.wait(for: [match], timeout: timeout) == .completed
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
