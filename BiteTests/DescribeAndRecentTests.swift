import BiteDomain
import BiteTestSupport
import Foundation
import Testing

@testable import Bite

struct DescribeTests {
    private let now = TestCalendar.date(2026, 10, 9, 13)

    private func model(recording inputs: InputRecorder) -> CaptureViewModel {
        CaptureViewModel(
            mode: .describe,
            analyzer: FakeMealAnalyzer { input throws(AnalysisError) in
                await inputs.record(input)
                return MealDraft(meal: Meal.sample())
            },
            now: { [now] in now })
    }

    @Test func typedDescriptionIsText() async throws {
        let inputs = InputRecorder()
        let model = model(recording: inputs)
        model.descriptionText = "  2 dosa and chutney \n"
        model.submitDescription()
        try await waitUntil { await inputs.last == "text:2 dosa and chutney" }
    }

    @Test func dictationAppendsToTypedTextAndMakesItVoice() async throws {
        let inputs = InputRecorder()
        let model = model(recording: inputs)
        model.descriptionText = "Poha"
        model.dictate("and", after: "Poha")
        model.dictate("and a chai", after: "Poha")
        #expect(model.descriptionText == "Poha and a chai")

        model.submitDescription()
        try await waitUntil { await inputs.last == "voice:Poha and a chai" }
    }

    @Test func clearingTheFieldForgetsTheDictation() {
        let model = model(recording: InputRecorder())
        model.dictate("rajma chawal", after: "")
        #expect(model.isDescriptionSpoken)
        model.descriptionText = ""
        #expect(!model.isDescriptionSpoken)
    }

    @Test func blankDescriptionCannotBeSubmitted() {
        let model = model(recording: InputRecorder())
        model.descriptionText = "   "
        #expect(!model.canSubmitDescription)
        model.submitDescription()
        #expect(model.phase == .capturing)
    }
}

struct DictationTests {
    @Test func reportsTranscriptsWhileListening() async throws {
        let dictation = Dictation(
            transcriber: FakeSpeechTranscriber(events: [.listening, .transcript("two"), .transcript("two idli")]))
        let transcripts = TranscriptLog()
        dictation.start(locale: Locale(identifier: "en_IN")) { transcripts.texts.append($0) }
        try await waitUntil { transcripts.texts == ["two", "two idli"] }
        #expect(dictation.state == .listening)

        dictation.finish()
        try await waitUntil { dictation.state == .idle }
        #expect(dictation.problem == nil)
    }

    @Test func keepsTheLatestMicrophoneLevelsWhileListening() async throws {
        let decibels = (0..<45).map { $0.isMultiple(of: 2) ? -45.0 : -50.0 }
        let events: [TranscriptionEvent] = [.listening] + decibels.map { .level(decibels: $0) } + [.transcript("done")]
        let dictation = Dictation(transcriber: FakeSpeechTranscriber(events: events))
        let transcripts = TranscriptLog()
        dictation.start(locale: .current) { transcripts.texts.append($0) }
        try await waitUntil { transcripts.texts == ["done"] }
        #expect(dictation.levels.count == Dictation.levelHistory)
        #expect(dictation.levels.allSatisfy { $0 > 0.5 })

        dictation.finish()
        try await waitUntil { dictation.state == .idle }
        #expect(dictation.levels.isEmpty)
    }

    @Test func stoppingBeforeTheMicrophoneStartsStopsAtOnce() async throws {
        let dictation = Dictation(transcriber: FakeSpeechTranscriber(events: [.listening]))
        dictation.start(locale: .current) { _ in }
        dictation.finish()
        try await waitUntil { dictation.state == .idle }
    }

    @Test func aRecogniserThatNeverFinishesStillStopsAndKeepsTheWords() async throws {
        let dictation = Dictation(
            transcriber: FakeSpeechTranscriber(events: [.listening, .transcript("two dosa")], ignoresFinish: true),
            finishTimeout: .milliseconds(100))
        let transcripts = TranscriptLog()
        dictation.start(locale: .current) { transcripts.texts.append($0) }
        try await waitUntil { dictation.state == .listening && transcripts.texts == ["two dosa"] }

        dictation.finish()
        #expect(dictation.state == .finishing)
        try await waitUntil { dictation.state == .idle }
        #expect(transcripts.texts == ["two dosa"])
        #expect(dictation.problem == nil)
    }

    @Test func stoppingBeforeAHangingMicrophoneStartsStillStops() async throws {
        let dictation = Dictation(
            transcriber: FakeSpeechTranscriber(events: [.listening], ignoresFinish: true),
            finishTimeout: .milliseconds(100))
        dictation.start(locale: .current) { _ in }
        dictation.finish()
        try await waitUntil { dictation.state == .idle }
    }

    @Test func deniedAccessExplainsItself() async throws {
        let dictation = Dictation(transcriber: FakeSpeechTranscriber(failure: .denied))
        dictation.start(locale: .current) { _ in }
        try await waitUntil { dictation.problem == .denied }
        #expect(dictation.state == .idle)
    }

    @Test func cancellingDropsTheSession() async throws {
        let dictation = Dictation(transcriber: FakeSpeechTranscriber(events: [.listening]))
        dictation.start(locale: .current) { _ in }
        dictation.cancel()
        #expect(dictation.state == .idle)
        try await Task.sleep(for: .milliseconds(50))
        #expect(dictation.state == .idle)
    }
}

struct LevelMeterTests {
    private func heights(_ decibels: [Double]) -> [Double] {
        var meter = LevelMeter()
        return decibels.map { meter.level(forDecibels: $0) }
    }

    @Test func silenceStaysFlat() {
        #expect(heights(Array(repeating: -70, count: 20)).allSatisfy { $0 == 0 })
        #expect(heights(Array(repeating: -80, count: 20)).allSatisfy { $0 == 0 })
    }

    @Test func quietSpeechFillsMoreThanHalfTheBars() {
        let speech = (0..<20).map { $0.isMultiple(of: 2) ? -45.0 : -50.0 }
        #expect(heights(speech).allSatisfy { $0 > 0.5 })
    }

    @Test func barsFallSmoothlyAfterAWord() {
        let result = heights([-20, -70, -70, -70])
        #expect(result[0] == 1)
        #expect(abs(result[1] - 0.6) < 0.0001)
        #expect(abs(result[2] - 0.36) < 0.0001)
        #expect(result[3] < result[2])
    }

    @Test func backgroundNoiseUnderALoudVoiceIsGated() {
        let result = heights([-15] + Array(repeating: -55, count: 15))
        #expect(result.last! < 0.01)
    }

    @Test func louderWindowsAreTaller() {
        let quiet = heights([-20, -70, -70, -70, -70, -70, -70, -70, -70, -40]).last!
        let loud = heights([-20, -70, -70, -70, -70, -70, -70, -70, -70, -30]).last!
        #expect(loud > quiet)
    }
}

struct RepeatMealTests {
    private let now = TestCalendar.date(2026, 10, 9, 13)

    @Test func repeatingARecentMealScalesItAndDropsThePhoto() {
        let model = CaptureViewModel(mode: .recent, analyzer: FakeMealAnalyzer.failing(.offline), now: { [now] in now })
        var original = Meal.sample(
            name: "Poha", loggedAt: now.addingTimeInterval(-86_400), items: [.sample(name: "Poha", calories: 300)])
        original.photos = [MealPhoto(mealID: original.id, fileName: "poha.heic", role: .primary)]
        model.portionMultiplier = .oneAndHalf
        model.repeatMeal(original)

        guard case .confirming(let draft) = model.phase else {
            Issue.record("Expected a draft")
            return
        }
        #expect(draft.meal.id != original.id)
        #expect(draft.meal.loggedAt == now)
        #expect(draft.meal.source == .repeatMeal)
        #expect(draft.meal.photos.isEmpty)
        #expect(draft.meal.totalNutrition.calories == 450)
    }

    @Test func repeatingAFavouriteUsesItsName() {
        let model = CaptureViewModel(mode: .recent, analyzer: FakeMealAnalyzer.failing(.offline), now: { [now] in now })
        model.repeatSavedMeal(SavedMeal(name: "Usual breakfast", items: [.sample(name: "Poha", calories: 300)]))
        guard case .confirming(let draft) = model.phase else {
            Issue.record("Expected a draft")
            return
        }
        #expect(draft.meal.name == "Usual breakfast")
        #expect(draft.meal.totalNutrition.calories == 300)
    }

    @Test func recentListIsDistinctAndFavouritesAreByName() async throws {
        let now = now
        let meals = [
            Meal.sample(name: "Chai", loggedAt: now.addingTimeInterval(-3600)),
            Meal.sample(name: "chai", loggedAt: now.addingTimeInterval(-7200)),
            Meal.sample(name: "Dal", loggedAt: now.addingTimeInterval(-86_400)),
            Meal.sample(name: "Old", loggedAt: now.addingTimeInterval(-RecentMeals.lookback - 3600)),
        ]
        let saved = FakeSavedMealStore(savedMeals: [
            SavedMeal(name: "zeera rice"), SavedMeal(name: "Aloo paratha"),
        ])
        let lists = RepeatMealsModel(
            mealStore: FakeMealStore(meals: meals), savedMealStore: saved, now: { now })

        let recent = Task { await lists.observeRecent() }
        let favourites = Task { await lists.observeSaved() }
        defer {
            recent.cancel()
            favourites.cancel()
        }
        try await waitUntil { lists.hasLoadedRecent && lists.hasLoadedSaved }
        #expect(lists.recentMeals.compactMap(\.name) == ["Chai", "Dal"])
        #expect(lists.savedMeals.map(\.name) == ["Aloo paratha", "zeera rice"])

        let paratha = try #require(lists.savedMeals.first)
        await lists.rename(paratha, to: "  Sunday paratha ")
        try await waitUntil { lists.savedMeals.map(\.name) == ["Sunday paratha", "zeera rice"] }

        await lists.rename(paratha, to: "   ")
        await lists.delete(paratha)
        try await waitUntil { lists.savedMeals.map(\.name) == ["zeera rice"] }
        #expect(!lists.actionFailed)
    }
}

private actor InputRecorder {
    private(set) var last: String?

    func record(_ input: MealInput) {
        switch input {
        case .text(let text): last = "text:\(text)"
        case .voice(let text): last = "voice:\(text)"
        default: last = "other"
        }
    }
}

@MainActor private final class TranscriptLog {
    var texts: [String] = []
}
