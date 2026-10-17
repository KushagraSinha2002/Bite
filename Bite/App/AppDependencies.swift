import BiteDomain
import BitePersistence
import BiteServices
import Foundation
import OSLog

/// The composition root: the only place that creates concrete services.
///
/// Features receive services through environment values typed as protocols
/// (see `AppEnvironment.swift`), so they never import `BitePersistence`.
struct AppDependencies {
    let mealStore: any MealStoring
    let savedMealStore: any SavedMealStoring
    let photoStore: any PhotoStoring
    let draftStore: any DraftStoring
    let mealAnalyzer: any MealAnalyzing
    let speechTranscriber: any SpeechTranscribing
    let cameraFactory: CameraFactory
    let preferences: AppPreferences
    /// Whether Settings offers the Private Cloud Compute second look.
    let offersPrivateCloudCompute: Bool
    /// Work to run once after launch, such as the photo orphan sweep.
    let startupMaintenance: @Sendable () async -> Void

    /// The running app: on-disk database, photo files and draft in the app container.
    static func live() throws -> AppDependencies {
        let photoStore = FilePhotoStore()
        let container = try BiteStore.makeContainer(.onDisk(BiteStore.defaultURL()))
        let mealStore = SwiftDataMealStore(container: container, photoStore: photoStore)
        let preferences = AppPreferences(defaults: .standard)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: mealStore,
            photoStore: photoStore,
            draftStore: FileDraftStore(),
            mealAnalyzer: makeAnalyzer(mealStore: mealStore, preferences: preferences),
            speechTranscriber: OnDeviceSpeechTranscriber(),
            cameraFactory: liveCamera,
            preferences: preferences,
            offersPrivateCloudCompute: hasPrivateCloudCompute,
            startupMaintenance: {
                do {
                    try await mealStore.removeOrphanedPhotos()
                } catch {
                    Log.persistence.error("Orphan photo sweep failed: \(error)")
                }
            }
        )
    }

    /// An empty in-memory store with photos and drafts in a temporary folder and fresh preferences.
    static func inMemory(defaultsSuiteName: String = UUID().uuidString) throws -> AppDependencies {
        let folder = URL.temporaryDirectory.appending(path: "Bite-\(UUID().uuidString)", directoryHint: .isDirectory)
        let photoStore = FilePhotoStore(
            directories: FilePhotoStore.Directories(
                originals: folder.appending(path: "Photos", directoryHint: .isDirectory),
                thumbnails: folder.appending(path: "Thumbnails", directoryHint: .isDirectory)
            )
        )
        let mealStore = SwiftDataMealStore(container: try BiteStore.makeContainer(.inMemory), photoStore: photoStore)
        let defaults = UserDefaults(suiteName: defaultsSuiteName) ?? .standard
        defaults.removePersistentDomain(forName: defaultsSuiteName)
        let preferences = AppPreferences(defaults: defaults)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: mealStore,
            photoStore: photoStore,
            draftStore: FileDraftStore(folder: folder.appending(path: "Drafts", directoryHint: .isDirectory)),
            mealAnalyzer: makeAnalyzer(mealStore: mealStore, preferences: preferences),
            speechTranscriber: OnDeviceSpeechTranscriber(),
            cameraFactory: testCamera(),
            preferences: preferences,
            offersPrivateCloudCompute: hasPrivateCloudCompute,
            startupMaintenance: {}
        )
    }

    /// UI tests: in-memory store, fake camera and analysis services, and no ambient
    /// animations, so XCUITest sees an idle, deterministic app.
    ///
    /// The recovery draft lives in a fixed folder that is emptied at launch unless
    /// ``LaunchArgument/restoreDraft`` is passed, so recovery can be tested across launches.
    static func uiTesting(seedSampleMeals: Bool) throws -> AppDependencies {
        let base = try inMemory(defaultsSuiteName: "com.kushagrasinha.Bite.uiTesting")
        base.preferences.reduceBiteAnimations = true
        if !LaunchArgument.isPresent(LaunchArgument.showGeminiConsent) {
            base.preferences.cloudRecognitionPrompted = true
        }
        let mealStore = base.mealStore
        let samples = (seedSampleMeals ? Meal.previewSamples(now: .now) : []) + scannedProductSample()
        let draftFolder = URL.temporaryDirectory.appending(path: "Bite-UITesting-Drafts", directoryHint: .isDirectory)
        if !LaunchArgument.isPresent(LaunchArgument.restoreDraft) {
            try? FileManager.default.removeItem(at: draftFolder)
        }
        let secondLook = uiTestingSecondLook(preferences: base.preferences)
        return AppDependencies(
            mealStore: mealStore,
            savedMealStore: base.savedMealStore,
            photoStore: base.photoStore,
            draftStore: FileDraftStore(folder: draftFolder),
            mealAnalyzer: uiTestingAnalyzer(
                mealStore: mealStore, preferences: base.preferences, secondLook: secondLook),
            speechTranscriber: uiTestingTranscriber() ?? base.speechTranscriber,
            cameraFactory: testCamera(
                barcode: LaunchArgument.value(after: LaunchArgument.fakeBarcode).flatMap { Barcode($0) },
                accessDenied: LaunchArgument.isPresent(LaunchArgument.cameraDenied)
            ),
            preferences: base.preferences,
            offersPrivateCloudCompute: hasPrivateCloudCompute || secondLook != nil,
            startupMaintenance: {
                for meal in samples {
                    _ = try? await mealStore.save(meal)
                }
            }
        )
    }

    /// The device camera; the fake camera in the simulator, which has none.
    private static var liveCamera: CameraFactory {
        #if DEBUG && targetEnvironment(simulator)
            testCamera()
        #else
            CameraFactory { CameraController() }
        #endif
    }

    /// The fake camera in Debug builds; the device camera otherwise.
    private static func testCamera(barcode: Barcode? = nil, accessDenied: Bool = false) -> CameraFactory {
        #if DEBUG
            CameraFactory { FakeCamera(access: accessDenied ? .denied : .authorized, barcode: barcode) }
        #else
            CameraFactory { CameraController() }
        #endif
    }

    /// Fixed product, label and (with ``LaunchArgument/fakeRecognition``) photo answers in
    /// Debug builds, or a failure named by ``LaunchArgument/analysisFailure``; the live
    /// analyzer otherwise. With ``LaunchArgument/liveProductLookup``, barcodes go to Open
    /// Food Facts.
    private static func uiTestingAnalyzer(
        mealStore: any MealStoring, preferences: AppPreferences, secondLook: (any SecondLooking)?
    ) -> any MealAnalyzing {
        #if DEBUG
            if let error = UITestingServices.analysisFailure() {
                return UITestingServices.FailingAnalyzer(error: error)
            }
            let productLookup: any ProductLookup =
                LaunchArgument.isPresent(LaunchArgument.liveProductLookup)
                ? openFoodFacts()
                : UITestingServices.ProductLookup(isOffline: LaunchArgument.isPresent(LaunchArgument.offline))
            return LiveMealAnalyzer(
                mealStore: mealStore,
                productLookup: productLookup,
                labelReader: UITestingServices.LabelReader(),
                catalog: foodCatalog,
                photoRecognizer: UITestingServices.photoRecognizer(catalog: foodCatalog),
                secondLook: secondLook
            )
        #else
            return makeAnalyzer(mealStore: mealStore, preferences: preferences)
        #endif
    }

    /// The fake second look ``LaunchArgument/fakePrivateCloudCompute`` asks for, in Debug builds.
    private static func uiTestingSecondLook(preferences: AppPreferences) -> (any SecondLooking)? {
        #if DEBUG
            UITestingServices.secondLook(catalog: foodCatalog, isOptedIn: preferences.privateCloudComputeSetting)
        #else
            nil
        #endif
    }

    /// The Parle-G meal ``LaunchArgument/seedScannedProduct`` asks for, in Debug builds.
    private static func scannedProductSample() -> [Meal] {
        #if DEBUG
            LaunchArgument.isPresent(LaunchArgument.seedScannedProduct)
                ? [UITestingServices.scannedProductMeal(now: .now)] : []
        #else
            []
        #endif
    }

    /// A transcriber that hears ``LaunchArgument/fakeTranscript`` in Debug builds, if given.
    private static func uiTestingTranscriber() -> (any SpeechTranscribing)? {
        #if DEBUG
            LaunchArgument.value(after: LaunchArgument.fakeTranscript).map {
                UITestingServices.SpeechTranscriber(transcript: $0)
            }
        #else
            nil
        #endif
    }

    /// The contact Open Food Facts asks every app to send in its User-Agent (ADR-007).
    private static let openFoodFactsContact = "kushagrasinha2002@gmail.com"

    private static func openFoodFacts() -> OpenFoodFactsClient {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return OpenFoodFactsClient(
            configuration: OpenFoodFactsClient.Configuration(appVersion: version, contact: openFoodFactsContact)
        )
    }

    private static func makeAnalyzer(mealStore: any MealStoring, preferences: AppPreferences) -> any MealAnalyzing {
        LiveMealAnalyzer(
            mealStore: mealStore,
            productLookup: openFoodFacts(),
            labelReader: VisionNutritionLabelReader(),
            descriptionParser: FoundationModelsDescriptionParser(catalog: foodCatalog),
            catalog: foodCatalog,
            photoRecognizer: photoRecognizer(catalog: foodCatalog, preferences: preferences),
            calibrator: calibrator,
            secondLook: nil
        )
    }

    /// Gemini when configured and allowed, then on-device Apple Intelligence, then a draft.
    private static func photoRecognizer(catalog: FoodCatalog?, preferences: AppPreferences) -> (any PhotoRecognizing)? {
        guard let catalog else { return nil }
        let gemini = geminiRecognizer(catalog: catalog, preferences: preferences)
        let onDevice = OnDevicePhotoRecognizer(
            catalog: catalog, models: Bundle.main.url(forResource: "CLIP", withExtension: nil))
        return FallbackPhotoRecognizer(
            primary: gemini, fallback: onDevice, isPrimaryEnabled: preferences.cloudRecognitionSetting)
    }

    private static func geminiRecognizer(catalog: FoodCatalog, preferences: AppPreferences) -> GeminiPhotoRecognizer? {
        guard let urlString = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
            let projectURL = URL(string: urlString), !urlString.isEmpty,
            let key = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String, !key.isEmpty
        else {
            return nil
        }
        return GeminiPhotoRecognizer(
            catalog: catalog,
            configuration: GeminiPhotoRecognizer.Configuration(
                functionURL: GeminiPhotoRecognizer.Configuration.functionURL(projectURL: projectURL),
                publishableKey: key,
                installID: preferences.installID
            ),
            isEnabled: preferences.cloudRecognitionSetting
        )
    }

    /// Whether the app has the Private Cloud Compute entitlement. Without it, Foundation
    /// Models stops the process when code touches Private Cloud Compute (ADR-009).
    static let hasPrivateCloudCompute = false

    private static func privateCloudSecondLook(preferences: AppPreferences) -> (any SecondLooking)? {
        guard hasPrivateCloudCompute, let foodCatalog else { return nil }
        return PrivateCloudSecondLook(catalog: foodCatalog, isOptedIn: preferences.privateCloudComputeSetting)
    }

    /// The fitted confidence curves; raw scores if the resource is missing, which
    /// `RecognitionTests` guards against.
    private static let calibrator: ConfidenceCalibrator = {
        do {
            return try ConfidenceCalibrator.bundled()
        } catch {
            Log.app.fault("Confidence calibration failed to load: \(error)")
            return ConfidenceCalibrator()
        }
    }()

    /// The bundled food catalog (ADR-010); `nil` only if the resource is missing, which
    /// `FoodCatalogTests` guards against.
    private static let foodCatalog: FoodCatalog? = {
        do {
            return try FoodCatalog.bundled()
        } catch {
            Log.app.fault("Food catalog failed to load: \(error)")
            return nil
        }
    }()

    /// Benchmark meals in `Documents/Benchmark`, shared through the Files app in Debug builds.
    static let benchmarkStore: any BenchmarkStoring = benchmarkLibrary

    /// Runs recognizer variants over ``benchmarkStore``'s meals; the CLIP model for V2 and V3
    /// goes in `Documents/Benchmark/models`.
    static let benchmarkRunner: any BenchmarkRunning = BenchmarkRunner(
        library: benchmarkLibrary, hasPrivateCloudCompute: hasPrivateCloudCompute)

    private static let benchmarkLibrary = BenchmarkLibrary(
        root: URL.documentsDirectory.appending(path: "Benchmark", directoryHint: .isDirectory))

    /// Previews: in-memory store, optionally seeded with today's sample meals.
    static func preview(seeded: Bool) async throws -> AppDependencies {
        let dependencies = try inMemory()
        if seeded {
            for meal in Meal.previewSamples(now: .now) {
                try await dependencies.mealStore.save(meal)
            }
        }
        return dependencies
    }
}
