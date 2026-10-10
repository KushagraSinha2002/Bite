import BiteDomain
import Foundation
import Observation

/// The capture sheet's state machine (see "The capture flow" in the Phase 1 plan).
///
/// Capturing → Analyzing → Confirming, or → Failed, whose actions lead back to capturing
/// or straight to confirming. A photo with several recognised foods goes through Selecting
/// first (PRD REC-4). Mode switches keep their state: typed text, the barcode
/// waiting for a label and the torch.
@Observable
final class CaptureViewModel {
    enum Phase: Hashable {
        case capturing
        case analyzing(CaptureInput)
        case selecting(MealDraft)
        case confirming(MealDraft)
        case failed(FailureContent)
    }

    var mode: CaptureMode
    /// The mode the sheet opened in.
    let initialMode: CaptureMode
    private(set) var phase: Phase = .capturing
    /// The Describe text, kept while switching modes.
    var descriptionText = "" {
        didSet {
            if descriptionText.isEmpty { isDescriptionSpoken = false }
        }
    }
    /// Whether any of the description was dictated, so the meal's source is voice.
    private(set) var isDescriptionSpoken = false
    /// Whether the keyboard is up for the description; the mode bar hides to make room.
    var isTypingDescription = false
    /// Whether Recent mode shows recent meals or favourites.
    var repeatList: RepeatList = .recent
    /// How much of a recent or saved meal to log again.
    var portionMultiplier: PortionMultiplier = .one
    /// A barcode the database didn't know, carried into Label mode and onto the item.
    private(set) var pendingBarcode: Barcode?
    /// Set by "Choose another photo"; the sheet shows the photo picker.
    var isLibraryPickerPresented = false
    /// Counts confirmed barcodes, so the sheet can play a haptic each time.
    private(set) var barcodeConfirmations = 0

    @ObservationIgnored private let analyzer: any MealAnalyzing
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var lastInput: MealInput?
    @ObservationIgnored private var lastError: AnalysisError?

    init(mode: CaptureMode, analyzer: any MealAnalyzing, now: @escaping () -> Date = { .now }) {
        self.mode = mode
        initialMode = mode
        self.analyzer = analyzer
        self.now = now
    }

    /// Analyses `input`, replacing any analysis in progress.
    func analyze(_ input: MealInput) {
        task?.cancel()
        lastInput = input
        if case .barcode(let barcode) = input {
            pendingBarcode = barcode
            barcodeConfirmations += 1
        }
        let kind = CaptureInput(input)
        phase = .analyzing(kind)
        let analyzer = analyzer
        task = Task {
            do throws(AnalysisError) {
                let draft = try await analyzer.analyze(input)
                guard !Task.isCancelled else { return }
                phase = draft.recognition != nil && draft.meal.items.count > 1 ? .selecting(draft) : .confirming(draft)
            } catch {
                guard !Task.isCancelled else { return }
                fail(error, input: kind)
            }
        }
    }

    /// Confirms the foods chosen from a photo (PRD REC-4).
    func confirmSelection(_ draft: MealDraft) {
        guard case .selecting = phase else { return }
        phase = .confirming(draft)
    }

    // MARK: Describe

    /// Whether there is a description to continue with.
    var canSubmitDescription: Bool {
        !descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Puts dictated words into the description, after any text typed before dictation began.
    func dictate(_ transcript: String, after typedText: String) {
        let typed = typedText.trimmingCharacters(in: .whitespacesAndNewlines)
        descriptionText = typed.isEmpty ? transcript : "\(typed) \(transcript)"
        if !transcript.isEmpty {
            isDescriptionSpoken = true
        }
    }

    /// Analyses the description, as voice when any of it was dictated.
    func submitDescription() {
        let text = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        analyze(isDescriptionSpoken ? .voice(text) : .text(text))
    }

    // MARK: Recent and saved

    /// Confirms a fresh copy of `meal` at the chosen portion (PRD CAP-7).
    func repeatMeal(_ meal: Meal) {
        guard phase == .capturing else { return }
        phase = .confirming(MealDraft.repeating(meal, multiplier: portionMultiplier.value, now: now()))
    }

    /// Confirms a fresh meal from a favourite at the chosen portion.
    func repeatSavedMeal(_ savedMeal: SavedMeal) {
        guard phase == .capturing else { return }
        phase = .confirming(MealDraft.repeating(savedMeal, multiplier: portionMultiplier.value, now: now()))
    }

    // MARK: Failures

    /// Shows the failure state for `error`, for failures found before analysis, such as a
    /// library photo that couldn't be downloaded.
    func fail(_ error: AnalysisError, input: CaptureInput) {
        lastError = error
        if let content = FailureContent(error: error, input: input) {
            phase = .failed(content)
        } else {
            phase = .capturing
        }
    }

    /// Stops the analysis in progress and returns to capturing.
    func cancelAnalysis() {
        task?.cancel()
        task = nil
        if case .analyzing = phase {
            phase = .capturing
        }
    }

    /// Switches mode. Only allowed while capturing.
    func select(_ mode: CaptureMode) {
        guard phase == .capturing else { return }
        self.mode = mode
    }

    /// Runs a failure action.
    func perform(_ action: FailureAction) {
        switch action {
        case .retake:
            phase = .capturing
        case .chooseAnotherPhoto:
            mode = .photo
            phase = .capturing
            isLibraryPickerPresented = true
        case .describeMeal:
            mode = .describe
            phase = .capturing
        case .scanLabel:
            mode = .label
            phase = .capturing
        case .saveAsUnknown:
            phase = .confirming(unknownDraft())
        case .enterValues:
            phase = .confirming(manualValuesDraft())
        case .tryAgain:
            if let lastInput {
                analyze(lastInput)
            } else {
                phase = .capturing
            }
        }
    }

    // MARK: Drafts made without analysis

    /// An Unknown meal (PRD CON-4), keeping the photo when it could be read.
    private func unknownDraft() -> MealDraft {
        let date = now()
        switch lastInput {
        case .photo(let photo, let source) where lastError != .imageUnreadable:
            return MealDraft(
                meal: Meal(loggedAt: date, source: source, createdAt: date, updatedAt: date), newPhotos: [photo])
        case .voice:
            return MealDraft(meal: Meal(loggedAt: date, source: .voice, createdAt: date, updatedAt: date))
        case .photo(_, let source):
            return MealDraft(meal: Meal(loggedAt: date, source: source, createdAt: date, updatedAt: date))
        default:
            return MealDraft(meal: Meal(loggedAt: date, source: .text, createdAt: date, updatedAt: date))
        }
    }

    /// One item without values for the user to fill in from the pack.
    private func manualValuesDraft() -> MealDraft {
        let date = now()
        let item = MealItem(name: "", provenance: .user, barcode: pendingBarcode)
        let source: MealSource = pendingBarcode == nil ? .label : .barcode
        return MealDraft(meal: Meal(loggedAt: date, source: source, items: [item], createdAt: date, updatedAt: date))
    }
}
