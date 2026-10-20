import BiteDomain
import BiteTestSupport
import Foundation
import Testing

@testable import Bite

struct CaptureViewModelTests {
    private let now = TestCalendar.date(2026, 10, 9, 13)
    private let barcode = Barcode("8901063093522")

    private func model(_ analyzer: some MealAnalyzing, mode: CaptureMode = .photo) -> CaptureViewModel {
        CaptureViewModel(mode: mode, analyzer: analyzer, now: { [now] in now })
    }

    @Test func successfulAnalysisConfirmsTheDraft() async throws {
        let draft = MealDraft(meal: Meal.sample(name: "Poha", loggedAt: now))
        let model = model(FakeMealAnalyzer { _ throws(AnalysisError) in draft })

        model.analyze(.text("poha"))
        #expect(model.phase == .analyzing(.text))
        try await waitUntil { model.phase == .confirming(draft) }
    }

    @Test func severalRecognisedFoodsAreSelectedFirst() async throws {
        let items = [MealItem.sample(name: "Roti"), MealItem.sample(name: "Cake")]
        let draft = MealDraft(meal: Meal.sample(loggedAt: now, items: items), recognition: DraftRecognition())
        let model = model(FakeMealAnalyzer { _ throws(AnalysisError) in draft })

        model.analyze(.photo(DraftPhoto(data: Data([1])), source: .camera))
        try await waitUntil { model.phase == .selecting(draft) }

        let kept = draft.keeping([items[0].id])
        model.confirmSelection(kept)
        #expect(model.phase == .confirming(kept))
    }

    @Test(arguments: [AnalysisError.productNotFound, .productHasNoValues])
    func unknownValuesOfferTheLabelAndCarryTheBarcode(_ error: AnalysisError) async throws {
        let barcode = try #require(barcode)
        let model = model(FakeMealAnalyzer.failing(error), mode: .barcode)

        model.analyze(.barcode(barcode))
        try await waitUntil { if case .failed = model.phase { true } else { false } }
        guard case .failed(let content) = model.phase else { return }
        #expect(content.actions == [.scanLabel, .enterValues])

        model.perform(.scanLabel)
        #expect(model.mode == .label)
        #expect(model.phase == .capturing)
        #expect(model.pendingBarcode == barcode)
    }

    @Test func enterValuesStartsAManualItemWithTheBarcode() async throws {
        let barcode = try #require(barcode)
        let model = model(FakeMealAnalyzer.failing(.offline), mode: .barcode)
        model.analyze(.barcode(barcode))
        try await waitUntil { if case .failed = model.phase { true } else { false } }

        model.perform(.enterValues)
        guard case .confirming(let draft) = model.phase else {
            Issue.record("Expected a draft")
            return
        }
        #expect(draft.meal.source == .barcode)
        #expect(draft.meal.items.count == 1)
        #expect(draft.meal.items.first?.barcode == barcode)
        #expect(draft.meal.items.first?.hasNutrition == false)
    }

    @Test func saveAsUnknownDropsAPhotoThatCouldNotBeRead() async throws {
        let model = model(FakeMealAnalyzer.failing(.imageUnreadable))
        model.analyze(.photo(DraftPhoto(data: Data([1, 2, 3])), source: .camera))
        try await waitUntil { if case .failed = model.phase { true } else { false } }

        model.perform(.saveAsUnknown)
        guard case .confirming(let draft) = model.phase else {
            Issue.record("Expected a draft")
            return
        }
        #expect(draft.meal.isUnknown)
        #expect(draft.newPhotos.isEmpty)
        #expect(draft.meal.source == .camera)
    }

    @Test func tryAgainRepeatsTheLastInput() async throws {
        let barcode = try #require(barcode)
        let calls = Counter()
        let model = model(
            FakeMealAnalyzer { _ throws(AnalysisError) in
                await calls.increment()
                throw .serviceUnavailable
            })
        model.analyze(.barcode(barcode))
        try await waitUntil { if case .failed = model.phase { true } else { false } }

        model.perform(.tryAgain)
        #expect(model.phase == .analyzing(.barcode))
        try await waitUntil { await calls.value == 2 }
    }

    @Test func cancellingIgnoresTheLateResult() async throws {
        let model = model(
            FakeMealAnalyzer { _ throws(AnalysisError) in
                try? await Task.sleep(for: .milliseconds(100))
                return MealDraft(meal: Meal.sample())
            })
        model.analyze(.text("dal"))
        model.cancelAnalysis()
        #expect(model.phase == .capturing)

        try await Task.sleep(for: .milliseconds(200))
        #expect(model.phase == .capturing)
    }

    @Test func modeSwitchesKeepTheDescription() {
        let model = model(FakeMealAnalyzer.failing(.offline), mode: .describe)
        model.descriptionText = "2 dosa"
        model.select(.photo)
        model.select(.describe)
        #expect(model.descriptionText == "2 dosa")
    }

    @Test func chooseAnotherPhotoOpensThePicker() async throws {
        let model = model(FakeMealAnalyzer.failing(.imageUnreadable), mode: .label)
        model.analyze(.photo(DraftPhoto(data: Data([1])), source: .library))
        try await waitUntil { if case .failed = model.phase { true } else { false } }

        model.perform(.chooseAnotherPhoto)
        #expect(model.mode == .photo)
        #expect(model.isLibraryPickerPresented)
    }
}

struct FailureContentTests {
    @Test func cancellationHasNoFailureState() {
        #expect(FailureContent(error: .cancelled, input: .barcode) == nil)
    }

    @Test func everyOtherErrorOffersAtLeastOneAction() {
        let inputs: [CaptureInput] = [
            .photo(fromLibrary: false), .photo(fromLibrary: true), .text, .voice, .barcode, .label,
        ]
        for error in AnalysisError.allCases where error != .cancelled {
            for input in inputs {
                let content = FailureContent(error: error, input: input)
                #expect(content?.actions.isEmpty == false, "\(error) from \(input)")
            }
        }
    }

    @Test func unreadablePhotoOffersEveryWayForward() {
        let content = FailureContent(error: .imageUnreadable, input: .photo(fromLibrary: false))
        #expect(content?.actions == [.retake, .chooseAnotherPhoto, .describeMeal, .saveAsUnknown])
    }

    @Test func unreadableLabelSuggestsRetakeOrEnteringValues() {
        #expect(FailureContent(error: .labelUnreadable, input: .label)?.actions == [.retake, .enterValues])
        #expect(FailureContent(error: .imageUnreadable, input: .label)?.actions == [.retake, .enterValues])
    }

    @Test func busyDatabaseOffersTryAgainFirst() {
        #expect(FailureContent(error: .serviceUnavailable, input: .barcode)?.actions.first == .tryAgain)
    }

    @Test func dailyLimitOnAPhotoOffersDescribeOrUnknown() {
        #expect(
            FailureContent(error: .dailyLimitReached, input: .photo(fromLibrary: false))?.actions
                == [.describeMeal, .saveAsUnknown])
    }
}

struct BarcodeConfirmerTests {
    @Test func needsTwoMatchingFrames() {
        var confirmer = BarcodeConfirmer()
        #expect(confirmer.read("8901063093522", symbology: .ean13) == nil)
        #expect(confirmer.read("8901063093522", symbology: .ean13) == Barcode("8901063093522"))
    }

    @Test func aDifferentReadingStartsOver() {
        var confirmer = BarcodeConfirmer()
        _ = confirmer.read("8901063093522", symbology: .ean13)
        _ = confirmer.read("8901063139329", symbology: .ean13)
        #expect(confirmer.read("8901063093522", symbology: .ean13) == nil)
    }

    @Test func rejectsWrongCheckDigits() {
        var confirmer = BarcodeConfirmer()
        _ = confirmer.read("8901063093521", symbology: .ean13)
        #expect(confirmer.read("8901063093521", symbology: .ean13) == nil)
    }

    @Test func reportsEachCodeOnceUntilReset() {
        var confirmer = BarcodeConfirmer()
        _ = confirmer.read("8901063093522", symbology: .ean13)
        _ = confirmer.read("8901063093522", symbology: .ean13)
        #expect(confirmer.read("8901063093522", symbology: .ean13) == nil)

        confirmer.reset()
        _ = confirmer.read("8901063093522", symbology: .ean13)
        #expect(confirmer.read("8901063093522", symbology: .ean13) != nil)
    }

    @Test func photoAnalysingDetailsNameGeminiThenPortions() {
        let steps = CaptureInput.photo(fromLibrary: false).progressDetails(cloudEnabled: true)
        #expect(
            steps.map { String(localized: $0) } == [
                "Sending photo to Gemini…",
                "Naming what's on the plate…",
                "Estimating portions…",
            ])
        #expect(CaptureInput.barcode.progressDetails(cloudEnabled: true).isEmpty)
    }

    @Test func photoAnalysingDetailsNameOnDeviceWhenGeminiIsOff() {
        let steps = CaptureInput.photo(fromLibrary: true).progressDetails(cloudEnabled: false)
        #expect(
            steps.map { String(localized: $0) } == [
                "Recognising on this iPhone…",
                "Matching Bite's food catalog…",
            ])
    }
}

private actor Counter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}
