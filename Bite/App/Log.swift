import OSLog

/// Loggers per category. Food names and notes are user data: log them with `privacy: .private`.
nonisolated enum Log {
    fileprivate static let subsystem = Bundle.main.bundleIdentifier ?? "com.kushagrasinha.Bite"

    /// Launch, composition and lifecycle.
    static let app = Logger(subsystem: subsystem, category: "app")
    /// Database and photo files.
    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    /// Screens and view models.
    static let ui = Logger(subsystem: subsystem, category: "ui")
    /// Camera, photo library and analysis.
    static let capture = Logger(subsystem: subsystem, category: "capture")
}

/// Signposted intervals in Instruments' Points of Interest, for timing the capture flow:
/// opening capture (PRD CAP-1), switching modes (CAP-8) and saving a meal (CON-6).
enum FlowSignpost {
    enum Flow: Hashable {
        /// From tapping a capture entry point to the capture sheet appearing.
        case captureOpen
        /// From tapping a mode to its view appearing.
        case modeSwitch
        /// From tapping Save to the meal being stored.
        case mealSave

        fileprivate var name: StaticString {
            switch self {
            case .captureOpen: "Capture opened"
            case .modeSwitch: "Mode switched"
            case .mealSave: "Meal saved"
            }
        }
    }

    private static let signposter = OSSignposter(subsystem: Log.subsystem, category: .pointsOfInterest)
    private static var openIntervals: [Flow: OSSignpostIntervalState] = [:]

    /// Starts timing `flow`, replacing an interval of the same flow that never ended.
    static func begin(_ flow: Flow) {
        openIntervals[flow] = signposter.beginInterval(flow.name, id: signposter.makeSignpostID())
    }

    /// Stops timing `flow`. Does nothing if it wasn't started.
    static func end(_ flow: Flow) {
        guard let state = openIntervals.removeValue(forKey: flow) else { return }
        signposter.endInterval(flow.name, state)
    }
}
