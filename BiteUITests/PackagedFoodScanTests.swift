import XCTest

/// Looks up every product in the Phase 1 packaged-food checklist in the real Open Food Facts
/// database and keeps a screenshot of each result, for checking by hand against
/// `docs/testing/phase-1-packaged-foods.md`. The camera is the fake one, so this checks the
/// lookup and the confirmation sheet, not reading a printed barcode.
///
/// Needs the network, so it is skipped unless `BITE_LIVE_SCAN=1` reaches the test runner:
/// run `scripts/scan-products.sh`.
final class PackagedFoodScanTests: XCTestCase {
    private struct Product {
        let number: Int
        let barcode: String
        let name: String
    }

    private let products: [Product] = [
        Product(number: 1, barcode: "8901719134845", name: "Parle-G Biscuit"),
        Product(number: 2, barcode: "8901719134852", name: "Parle G biscuit (implausible values)"),
        Product(number: 3, barcode: "8901063139329", name: "Britannia Bourbon"),
        Product(number: 4, barcode: "8906010500764", name: "Balaji wafers chataka pataka"),
        Product(number: 5, barcode: "8901063093522", name: "Britannia Good Day Cashew"),
        Product(number: 6, barcode: "8901058017687", name: "Maggi"),
        Product(number: 7, barcode: "8901063162914", name: "Britannia Marie Gold"),
        Product(number: 8, barcode: "8901764042911", name: "Thums Up"),
        Product(number: 9, barcode: "8901491100519", name: "Kurkure"),
        Product(number: 10, barcode: "8901262010016", name: "Amul Butter"),
        Product(number: 11, barcode: "8901262200196", name: "Amul Masti Buttermilk"),
        Product(number: 12, barcode: "8901030897542", name: "Kissan Tomato Ketchup"),
        Product(number: 13, barcode: "8901719135248", name: "Parle Krackjack"),
        Product(number: 14, barcode: "8906010500023", name: "Balaji Potato Wafers (implausible values)"),
        Product(number: 15, barcode: "8901595862962", name: "Ching's Schezwan Chutney"),
        Product(number: 16, barcode: "3017620425035", name: "Nutella"),
        Product(number: 17, barcode: "5449000000996", name: "Coca-Cola"),
        Product(number: 18, barcode: "7622202225512", name: "Oreo"),
        Product(number: 19, barcode: "5000108478119", name: "Quaker Oats"),
        Product(number: 20, barcode: "90162602", name: "Red Bull"),
        Product(number: 21, barcode: "7613035833272", name: "Perrier (no values)"),
        Product(number: 22, barcode: "8900000000005", name: "Unknown product"),
    ]

    override func setUpWithError() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["BITE_LIVE_SCAN"] == "1",
            "Live Open Food Facts scan; run scripts/scan-products.sh")
        continueAfterFailure = true
        executionTimeAllowance = 900
    }

    @MainActor
    func testScanEveryChecklistProduct() throws {
        for product in products {
            XCTContext.runActivity(named: label(product)) { _ in
                scan(product)
            }
        }
    }

    @MainActor
    private func scan(_ product: Product) {
        let app = XCUIApplication.bite(["-fake-barcode", product.barcode, "-live-product-lookup"])
        app.launch()
        app.buttons["home-capture-barcode"].tap()

        let editor = app.buttons["editor-save"]
        let failure = app.element("capture-failure")
        let deadline = Date.now.addingTimeInterval(30)
        while !editor.exists, !failure.exists, Date.now < deadline {
            _ = editor.waitForExistence(timeout: 1)
        }
        keepScreenshot(of: app, named: "\(label(product)) - top")
        if editor.exists {
            app.swipeUp()
            keepScreenshot(of: app, named: "\(label(product)) - values")
        }
        app.terminate()
    }

    private func label(_ product: Product) -> String {
        String(format: "%02d", product.number) + " \(product.name) \(product.barcode)"
    }

    @MainActor
    private func keepScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
