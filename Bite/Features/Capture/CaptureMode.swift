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
