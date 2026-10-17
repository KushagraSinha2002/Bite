import Foundation

/// Process arguments that change how the app starts. UI tests pass these through
/// `XCUIApplication.launchArguments`.
enum LaunchArgument {
    /// Start with an empty in-memory store, fresh preferences and no ambient animations.
    static let uiTesting = "-ui-testing"
    /// With ``uiTesting``: seed the in-memory store with sample meals.
    static let seedSampleMeals = "-seed-sample-meals"
    /// With ``uiTesting``: the fake camera reads this barcode, given as the next argument.
    static let fakeBarcode = "-fake-barcode"
    /// With ``uiTesting``: look barcodes up in Open Food Facts instead of the fixed product
    /// database, to check real products end to end. Needs the network.
    static let liveProductLookup = "-live-product-lookup"
    /// With ``uiTesting``: the product database can't be reached, as in Airplane Mode.
    /// Barcodes logged before still come from history.
    static let offline = "-offline"
    /// With ``uiTesting``: a Parle-G pack scanned yesterday is in history.
    static let seedScannedProduct = "-seed-scanned-product"
    /// With ``uiTesting``: dictation hears the next argument instead of the microphone.
    static let fakeTranscript = "-fake-transcript"
    /// With ``uiTesting``: the fake camera behaves as if access was denied.
    static let cameraDenied = "-camera-denied"
    /// With ``uiTesting``: every analysis fails with the `AnalysisError` case named by the
    /// next argument, such as `imageUnreadable`.
    static let analysisFailure = "-analysis-failure"
    /// With ``uiTesting``: keep the recovery draft from the previous launch instead of
    /// starting clean, to test unsaved-meal recovery.
    static let restoreDraft = "-restore-draft"
    /// With ``uiTesting``: photos are recognised as the fixed foods of the scenario named by
    /// the next argument (`plate`, `sure` or `unsure`), as in `UITestingServices.PhotoRecognizer`.
    static let fakeRecognition = "-fake-recognition"
    /// With ``uiTesting``: Settings offers Private Cloud Compute, and its second look gives
    /// the answer named by the next argument (`checked` or `limit`), as in
    /// `UITestingServices.SecondLook`.
    static let fakePrivateCloudCompute = "-fake-private-cloud-compute"
    /// With ``uiTesting``: show the Gemini consent sheet on the first photo, instead of
    /// skipping it so other UI tests can take photos.
    static let showGeminiConsent = "-show-gemini-consent"

    /// Whether the app was launched with `argument`.
    static func isPresent(_ argument: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(argument)
    }

    /// The argument after `argument`, such as the code after ``fakeBarcode``.
    static func value(after argument: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
