import XCTest

/// Photo recognition in the capture and confirmation sheets (PRD REC-2 to REC-6, CON-2),
/// with fixed recognition answers (`-fake-recognition`).
final class RecognitionFlowTests: XCTestCase {
    private let timeout: TimeInterval = 5

    override func setUpWithError() throws {
        continueAfterFailure = false
        executionTimeAllowance = 360
    }

    @MainActor
    private func takePhoto(scenario: String) -> XCUIApplication {
        let app = XCUIApplication.bite(["-fake-recognition", scenario])
        app.launch()
        takePhoto(in: app)
        return app
    }

    @MainActor
    private func takePhoto(in app: XCUIApplication) {
        app.buttons["home-capture-photo"].tap()
        let shutter = app.buttons["capture-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))
        shutter.tap()
    }

    /// Launches with Private Cloud Compute answering `answer` and turns it on in Settings,
    /// where it starts off.
    @MainActor
    private func optInToPrivateCloudCompute(answer: String) -> XCUIApplication {
        let app = XCUIApplication.bite(["-fake-recognition", "unsure", "-fake-private-cloud-compute", answer])
        app.launch()
        app.buttons["home-settings"].tap()
        let toggle = app.switches["settings-private-cloud-compute"]
        XCTAssertTrue(toggle.waitForExistence(timeout: timeout))
        XCTAssertEqual(toggle.value as? String, "0", "Off until the user opts in")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["settings-close"].tap()
        return app
    }

    @MainActor
    func testSeveralFoodsAreSelectedBeforeConfirming() throws {
        let app = takePhoto(scenario: "plate")

        let continueButton = app.buttons["selection-continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: timeout))
        for index in 0..<3 {
            XCTAssertTrue(app.element("selection-item-\(index)").exists, "item \(index)")
        }
        app.element("selection-item-2").tap()
        continueButton.tap()

        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.textFields["item-name-0"].value as? String, "Roti")
        XCTAssertEqual(app.textFields["item-name-1"].value as? String, "Dal")
        XCTAssertFalse(app.textFields["item-name-2"].exists, "Unticked rice must not be logged")
        XCTAssertEqual(app.textFields["editor-name"].value as? String, "Roti and Dal")
        XCTAssertEqual(app.staticTexts["recognition-summary"].label, "I'm least sure how much dal there is.")
        XCTAssertEqual(app.element("item-identity-confidence-0").label, "High identity")
        XCTAssertEqual(app.element("item-portion-confidence-1").label, "Medium portion")
        let dalPortion = app.buttons["item-portion-1"].value as? String ?? ""
        XCTAssertTrue(dalPortion.hasPrefix("About"), "Natural portion at medium confidence, not grams: \(dalPortion)")

        app.buttons["editor-save"].tap()
        let row = app.newestTodayMeal()
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(row.label.contains("Roti and Dal"))
    }

    @MainActor
    func testTappingThePhotoAddsAMissedFood() throws {
        let app = takePhoto(scenario: "plate")

        let photo = app.element("selection-photo")
        XCTAssertTrue(photo.waitForExistence(timeout: timeout))
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.85)).tap()
        XCTAssertTrue(app.element("selection-item-3").waitForExistence(timeout: timeout))
        app.buttons["selection-continue"].tap()

        XCTAssertTrue(app.textFields["item-name-3"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.textFields["item-name-3"].value as? String, "Item name")
    }

    @MainActor
    func testMeasuredPortionShowsGramsAndSavesWithoutAsking() throws {
        let app = takePhoto(scenario: "sure")

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        XCTAssertFalse(app.buttons["selection-continue"].exists, "One food needs no selection step")
        XCTAssertEqual(app.staticTexts["recognition-summary"].label, "I'm fairly sure about everything here.")
        XCTAssertFalse(app.buttons["recognition-another-angle"].exists)
        let portion = app.buttons["item-portion-0"].value as? String ?? ""
        XCTAssertTrue(portion.hasSuffix(" g)"), "Grams at high portion confidence: \(portion)")

        save.tap()
        XCTAssertFalse(app.buttons["low-confidence-save"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.newestTodayMeal().waitForExistence(timeout: timeout))
    }

    @MainActor
    func testUnsureMealAsksBeforeSavingAndAnotherAngleHelps() throws {
        let app = takePhoto(scenario: "unsure")

        let save = app.buttons["editor-save"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        save.tap()
        let saveAnyway = app.buttons["low-confidence-save"].firstMatch
        XCTAssertTrue(saveAnyway.waitForExistence(timeout: timeout))
        app.staticTexts["recognition-summary"].tap()
        XCTAssertTrue(saveAnyway.waitForNonExistence(timeout: timeout))

        app.buttons["recognition-another-angle"].tap()
        let shutter = app.buttons["capture-shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: timeout))
        shutter.tap()
        let merge = app.buttons["angle-merge"].firstMatch
        XCTAssertTrue(merge.waitForExistence(timeout: timeout))
        merge.tap()

        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        XCTAssertEqual(app.element("item-portion-confidence-0").label, "High portion")
        XCTAssertFalse(app.buttons["recognition-another-angle"].exists)
        save.tap()
        XCTAssertFalse(app.buttons["low-confidence-save"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.newestTodayMeal().waitForExistence(timeout: timeout))
    }

    @MainActor
    func testPrivateCloudComputeChecksUnsureFoodsAfterOptingIn() throws {
        let app = optInToPrivateCloudCompute(answer: "checked")
        takePhoto(in: app)

        let badge = app.element("item-cloud-checked-0")
        XCTAssertTrue(badge.waitForExistence(timeout: timeout))
        XCTAssertEqual(badge.label, "Checked with Private Cloud Compute")
        XCTAssertEqual(app.element("item-identity-confidence-0").label, "High identity")
        XCTAssertFalse(app.staticTexts["recognition-cloud-limit"].exists)
    }

    @MainActor
    func testPrivateCloudComputeDailyLimitKeepsTheDeviceEstimate() throws {
        let app = optInToPrivateCloudCompute(answer: "limit")
        takePhoto(in: app)

        let note = app.staticTexts["recognition-cloud-limit"]
        XCTAssertTrue(note.waitForExistence(timeout: timeout))
        XCTAssertEqual(app.textFields["item-name-0"].value as? String, "Rice")
        XCTAssertEqual(app.element("item-identity-confidence-0").label, "Low identity")
        XCTAssertFalse(app.element("item-cloud-checked-0").exists)
    }

    @MainActor
    func testSettingsHidesPrivateCloudComputeWithoutTheEntitlement() throws {
        let app = XCUIApplication.bite()
        app.launch()
        app.buttons["home-settings"].tap()
        XCTAssertTrue(app.switches["settings-hide-calories"].waitForExistence(timeout: timeout))
        XCTAssertTrue(app.switches["settings-cloud-recognition"].exists)
        XCTAssertFalse(app.switches["settings-private-cloud-compute"].exists)
    }

    @MainActor
    func testFirstPhotoAsksBeforeSendingToGemini() throws {
        let app = XCUIApplication.bite(["-show-gemini-consent"])
        app.launch()
        takePhoto(in: app)
        XCTAssertTrue(app.descendants(matching: .any)["gemini-consent"].waitForExistence(timeout: timeout))
        app.buttons["gemini-consent-not-now"].tap()
        XCTAssertTrue(app.buttons["editor-save"].waitForExistence(timeout: timeout))
    }

    @MainActor
    func testSettingsShowsVersionAndCameraGeminiToggleMatches() throws {
        let app = XCUIApplication.bite()
        app.launch()
        app.buttons["home-settings"].tap()
        let version = app.staticTexts["settings-version"]
        XCTAssertTrue(version.waitForExistence(timeout: timeout))
        XCTAssertTrue(version.label.hasPrefix("Bite "), version.label)
        XCTAssertTrue(version.label.contains("("), version.label)

        let settingsToggle = app.switches["settings-cloud-recognition"]
        XCTAssertEqual(settingsToggle.value as? String, "0")
        settingsToggle.switches.firstMatch.tap()
        XCTAssertEqual(settingsToggle.value as? String, "1")
        app.buttons["settings-close"].tap()

        app.buttons["home-capture-photo"].tap()
        let cameraToggle = app.switches["capture-cloud-recognition"]
        XCTAssertTrue(cameraToggle.waitForExistence(timeout: timeout))
        XCTAssertEqual(cameraToggle.value as? String, "1")
    }

    @MainActor
    func testCameraGeminiToggleAsksForConsentTheFirstTime() throws {
        let app = XCUIApplication.bite(["-show-gemini-consent"])
        app.launch()
        app.buttons["home-capture-photo"].tap()
        let cameraToggle = app.switches["capture-cloud-recognition"]
        XCTAssertTrue(cameraToggle.waitForExistence(timeout: timeout))
        cameraToggle.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["gemini-consent"].waitForExistence(timeout: timeout))
        app.buttons["gemini-consent-not-now"].tap()
        XCTAssertTrue(cameraToggle.waitForExistence(timeout: timeout))
        XCTAssertEqual(cameraToggle.value as? String, "0")
    }
}
