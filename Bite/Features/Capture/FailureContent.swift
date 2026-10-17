import BiteDomain
import Foundation

/// Something the user can do from a failure state (PRD REC-8).
enum FailureAction: Hashable {
    case retake
    case chooseAnotherPhoto
    case describeMeal
    case saveAsUnknown
    case scanLabel
    case enterValues
    case tryAgain

    var title: LocalizedStringResource {
        switch self {
        case .retake: .failureActionRetake
        case .chooseAnotherPhoto: .failureActionChooseAnotherPhoto
        case .describeMeal: .failureActionDescribeMeal
        case .saveAsUnknown: .failureActionSaveAsUnknown
        case .scanLabel: .failureActionScanLabel
        case .enterValues: .failureActionEnterValues
        case .tryAgain: .commonTryAgain
        }
    }
}

/// The one mapping from an analysis error to what the capture sheet shows: Bite's
/// expression, a calm message and the actions, most useful first. Raw errors never show.
struct FailureContent: Hashable {
    let error: AnalysisError
    let expression: MascotExpression
    let message: LocalizedStringResource
    let actions: [FailureAction]

    /// The failure state for `error`, or `nil` for a cancellation, which just returns to capture.
    init?(error: AnalysisError, input: CaptureInput) {
        self.error = error
        switch error {
        case .cancelled:
            return nil
        case .noFoodDetected:
            expression = .curious
            message = .failureNoFood
            actions =
                input == .text || input == .voice
                ? [.describeMeal, .saveAsUnknown] : [.retake, .describeMeal, .saveAsUnknown]
        case .imageUnreadable where input == .label, .labelUnreadable:
            expression = .uhOh
            message = .failureLabelUnreadable
            actions = [.retake, .enterValues]
        case .imageUnreadable:
            expression = .uhOh
            message = .failureImageUnreadable
            actions =
                input == .photo(fromLibrary: true)
                ? [.chooseAnotherPhoto, .retake, .describeMeal, .saveAsUnknown]
                : [.retake, .chooseAnotherPhoto, .describeMeal, .saveAsUnknown]
        case .productNotFound:
            expression = .curious
            message = .failureProductNotFound
            actions = [.scanLabel, .enterValues]
        case .productHasNoValues:
            expression = .curious
            message = .failureProductHasNoValues
            actions = [.scanLabel, .enterValues]
        case .offline:
            expression = .empathy
            message = .failureOffline
            actions = [.scanLabel, .enterValues]
        case .serviceUnavailable:
            expression = .empathy
            message = .failureServiceUnavailable
            actions = [.tryAgain, .scanLabel, .enterValues]
        case .dailyLimitReached:
            expression = .empathy
            message = .failureDailyLimit
            actions =
                input == .photo(fromLibrary: true) || input == .photo(fromLibrary: false)
                ? [.describeMeal, .saveAsUnknown] : [.tryAgain, .enterValues]
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.error == rhs.error && lhs.actions == rhs.actions
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(error)
        hasher.combine(actions)
    }
}
