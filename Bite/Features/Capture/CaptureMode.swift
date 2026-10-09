import BiteDomain
import Foundation

/// The modes in the capture sheet's bottom bar, in display order.
enum CaptureMode: String, CaseIterable, Identifiable, Hashable {
    case photo
    case barcode
    case label
    case describe
    case recent

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .photo: .captureModePhoto
        case .barcode: .captureModeBarcode
        case .label: .captureModeLabel
        case .describe: .captureModeDescribe
        case .recent: .captureModeRecent
        }
    }

    /// The SF Symbol for the mode's entry points.
    var symbolName: String {
        switch self {
        case .photo: "camera.fill"
        case .barcode: "barcode.viewfinder"
        case .label: "doc.text.viewfinder"
        case .describe: "text.bubble.fill"
        case .recent: "arrow.counterclockwise"
        }
    }

    /// Whether the mode shows the camera.
    var usesCamera: Bool {
        switch self {
        case .photo, .barcode, .label: true
        case .describe, .recent: false
        }
    }
}

/// What kind of input is being analysed, for progress text and failure actions.
enum CaptureInput: Hashable {
    case photo(fromLibrary: Bool)
    case text
    case voice
    case barcode
    case label

    init(_ input: MealInput) {
        switch input {
        case .photo(_, let source): self = .photo(fromLibrary: source == .library)
        case .text: self = .text
        case .voice: self = .voice
        case .barcode: self = .barcode
        case .label: self = .label
        }
    }
}

/// The two lists in Recent mode.
enum RepeatList: Hashable, CaseIterable, Identifiable {
    case recent
    case saved

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .recent: .repeatListRecent
        case .saved: .repeatListSaved
        }
    }
}

/// How much of a recent or saved meal to log again (PRD CAP-7).
enum PortionMultiplier: Double, Hashable, CaseIterable, Identifiable {
    case half = 0.5
    case one = 1
    case oneAndHalf = 1.5
    case double = 2

    var id: Self { self }
    var value: Double { rawValue }
}
