import BiteDomain
import BiteTestSupport
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import BiteServices

struct LiveMealAnalyzerTests {
    private let now = TestCalendar.date(2026, 10, 9, 13)
    private let barcode = Barcode("8901719134845")

    private func analyzer(
        store: FakeMealStore = FakeMealStore(),
        lookup: FakeProductLookup = FakeProductLookup(),
        label: FakeLabelReader = FakeLabelReader(result: .failure(.labelUnreadable))
    ) -> LiveMealAnalyzer {
        let now = now
        return LiveMealAnalyzer(mealStore: store, productLookup: lookup, labelReader: label, now: { now })
    }

    @Test func textBecomesItemsWithoutValues() async throws {
        let draft = try await analyzer().analyze(.text("2 idli with sambar"))

        #expect(draft.meal.source == .text)
        #expect(draft.meal.name == "Idli and Sambar")
        #expect(draft.meal.items.map(\.name) == ["Idli", "Sambar"])
        #expect(draft.meal.nutritionCompleteness == .none)
        #expect(draft.meal.loggedAt == now)
        #expect(draft.meal.healthSyncEnabled == false)
    }

    @Test func textWithCatalogGetsCatalogValuesAndConfidence() async throws {
        let catalog = try FoodCatalog.bundled()
        let now = now
        let analyzer = LiveMealAnalyzer(
            mealStore: FakeMealStore(), productLookup: FakeProductLookup(),
            labelReader: FakeLabelReader(result: .failure(.labelUnreadable)), catalog: catalog, now: { now })

        let draft = try await analyzer.analyze(.text("2 idli with sambar and something unusual"))

        #expect(draft.meal.items.map(\.name) == ["Idli", "Sambar", "Something unusual"])
        #expect(draft.meal.nutritionCompleteness == .partial)
        #expect(draft.facts.count == 2)
        #expect(draft.meal.items[0].provenance == .estimate)
        #expect(draft.meal.overallConfidence != nil)
        #expect(draft.meal.items[2].nutrition == nil)
    }

    @Test func voiceIsMarkedAsVoice() async throws {
        #expect(try await analyzer().analyze(.voice("poha")).meal.source == .voice)
    }

    @Test func emptyDescriptionFindsNoFood() async {
        await #expect(throws: AnalysisError.noFoodDetected) { try await analyzer().analyze(.text("   ")) }
    }

    @Test func photoKeepsThePhotoAndInventsNothing() async throws {
        let photo = DraftPhoto(data: try TestImages.jpeg(), capturedAt: now.addingTimeInterval(-3600))
        let draft = try await analyzer().analyze(.photo(photo, source: .camera))

        #expect(draft.meal.items.isEmpty)
        #expect(draft.meal.name == nil)
        #expect(draft.newPhotos.map(\.id) == [photo.id])
        #expect(draft.newPhotos.first?.capturedAt == photo.capturedAt)
        #expect(draft.meal.loggedAt == now)
        #expect(!draft.isTimeFromPhoto)
    }

    @Test func libraryPhotoUsesItsRecentCaptureTime() async throws {
        let taken = now.addingTimeInterval(-2 * 3600)
        let draft = try await analyzer().analyze(
            .photo(DraftPhoto(data: try TestImages.jpeg(), capturedAt: taken), source: .library))

        #expect(draft.meal.loggedAt == taken)
        #expect(draft.isTimeFromPhoto)
    }

    @Test func libraryPhotoTimeComesFromExifAndIsDownsampled() async throws {
        let data = try TestImages.jpeg(
            width: 4000, height: 3000, dateTimeOriginal: "2026:10:09 13:00:00", offset: "+05:30")
        let draft = try await analyzer().analyze(.photo(DraftPhoto(data: data), source: .library))

        #expect(draft.isTimeFromPhoto)
        #expect(draft.meal.loggedAt == TestCalendar.date(2026, 10, 9, 13))
        let photo = try #require(draft.newPhotos.first)
        let source = try #require(CGImageSourceCreateWithData(photo.data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == ImageDownsampler.maxPixelSize)
    }

    @Test func libraryPhotoOlderThanAWeekUsesNow() async throws {
        let draft = try await analyzer().analyze(
            .photo(
                DraftPhoto(data: try TestImages.jpeg(), capturedAt: now.addingTimeInterval(-8 * 86_400)),
                source: .library))
        #expect(draft.meal.loggedAt == now)
        #expect(!draft.isTimeFromPhoto)
    }

    @Test func unreadablePhotoFails() async {
        await #expect(throws: AnalysisError.imageUnreadable) {
            try await analyzer().analyze(.photo(DraftPhoto(data: Data([0, 1, 2])), source: .camera))
        }
    }

    @Test func barcodeLooksUpProductWithDefaultServing() async throws {
        let barcode = try #require(barcode)
        let product = ProductRecord.sample(barcode: barcode)
        let lookup = FakeProductLookup(results: [barcode: .success(product)])

        let draft = try await analyzer(lookup: lookup).analyze(.barcode(barcode))
        let item = try #require(draft.meal.items.first)

        #expect(draft.meal.source == .barcode)
        #expect(item.name == "Parle-G Glucose Biscuits")
        #expect(item.barcode == barcode)
        #expect(item.provenance == .database)
        #expect(item.nutrition == product.facts.perServing)
        #expect(item.provenance(of: .calories) == .database)
        #expect(item.portion == Portion(amount: 1, unit: .serving, label: "4 biscuits (18.8 g)"))
        #expect(draft.facts[item.id] == product.facts)
    }

    @Test func barcodeLoggedBeforeComesFromHistoryWithoutNetwork() async throws {
        let barcode = try #require(barcode)
        var remembered = MealItem.sample(name: "Parle-G", calories: 85, provenance: .database)
        remembered.barcode = barcode
        let store = FakeMealStore(meals: [.sample(loggedAt: now.addingTimeInterval(-86_400), items: [remembered])])
        let lookup = FakeProductLookup()

        let draft = try await analyzer(store: store, lookup: lookup).analyze(.barcode(barcode))

        #expect(await lookup.requestedBarcodes.isEmpty)
        let item = try #require(draft.meal.items.first)
        #expect(item.id != remembered.id)
        #expect(item.name == "Parle-G")
        #expect(item.nutrition == remembered.nutrition)
        #expect(item.barcode == barcode)
    }

    @Test(arguments: [AnalysisError.productNotFound, .offline, .serviceUnavailable])
    func barcodeFailuresPassThrough(_ error: AnalysisError) async throws {
        let barcode = try #require(barcode)
        let lookup = FakeProductLookup(results: [barcode: .failure(error)])
        await #expect(throws: error) { try await analyzer(lookup: lookup).analyze(.barcode(barcode)) }
    }

    @Test func productWithoutValuesAsksForTheLabel() async throws {
        let barcode = try #require(barcode)
        let product = ProductRecord(
            barcode: barcode, name: "Parle-G", facts: NutritionFacts(missingFields: Set(Nutrition.Field.allCases)))
        let lookup = FakeProductLookup(results: [barcode: .success(product)])

        await #expect(throws: AnalysisError.productHasNoValues) {
            try await analyzer(lookup: lookup).analyze(.barcode(barcode))
        }
    }

    @Test func labelGivesOneUnnamedItemWithLabelValues() async throws {
        let facts = NutritionFacts(
            per100: Nutrition(calories: 500, protein: 7, carbohydrates: 60, fat: 25), missingFields: [])
        let reader = FakeLabelReader(result: .success(LabelReading(facts: facts)))
        let barcode = try #require(barcode)

        let draft = try await analyzer(label: reader).analyze(.label(imageData: Data(), barcode: barcode))
        let item = try #require(draft.meal.items.first)

        #expect(draft.meal.source == .label)
        #expect(draft.meal.name == nil)
        #expect(item.name.isEmpty)
        #expect(item.provenance == .label)
        #expect(item.portion == Portion(amount: 100, unit: .gram))
        #expect(item.nutrition == facts.per100)
        #expect(item.barcode == barcode)
        #expect(draft.facts[item.id] == facts)
    }

    @Test func labelFailurePassesThrough() async {
        await #expect(throws: AnalysisError.labelUnreadable) {
            try await analyzer().analyze(.label(imageData: Data(), barcode: nil))
        }
    }

    @Test func cancelledTaskThrowsCancelled() async {
        let analyzer = analyzer()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await analyzer.analyze(.text("tea"))
        }
        await #expect(throws: AnalysisError.cancelled) { try await task.value }
    }
}

struct ImageDownsamplerTests {
    @Test func largePhotoIsCappedAndCaptureTimeRead() throws {
        let data = try TestImages.jpeg(
            width: 4000, height: 3000, dateTimeOriginal: "2026:10:08 20:15:00", offset: "+05:30")
        let photo = try ImageDownsampler.draftPhoto(from: data)

        let source = try #require(CGImageSourceCreateWithData(photo.data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 2048)
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifDateTimeOriginal] == nil)
        #expect(photo.capturedAt == TestCalendar.date(2026, 10, 8, 20, 15))
    }

    @Test func photoWithoutMetadataHasNoCaptureTime() throws {
        #expect(try ImageDownsampler.draftPhoto(from: TestImages.jpeg()).capturedAt == nil)
    }

    @Test func notAnImageThrows() {
        #expect(throws: AnalysisError.imageUnreadable) { try ImageDownsampler.draftPhoto(from: Data("nope".utf8)) }
    }
}

enum TestImages {
    static func jpeg(
        width: Int = 64,
        height: Int = 48,
        dateTimeOriginal: String? = nil,
        offset: String? = nil
    ) throws -> Data {
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 0.9, green: 0.5, blue: 0.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let output = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil))
        var exif: [CFString: Any] = [:]
        exif[kCGImagePropertyExifDateTimeOriginal] = dateTimeOriginal
        exif[kCGImagePropertyExifOffsetTimeOriginal] = offset
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyExifDictionary: exif] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
