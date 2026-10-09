import OSLog

/// Loggers per category. Food names and notes are user data: log them with `privacy: .private`.
nonisolated enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.kushagrasinha.Bite"

    /// Launch, composition and lifecycle.
    static let app = Logger(subsystem: subsystem, category: "app")
    /// Database and photo files.
    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    /// Screens and view models.
    static let ui = Logger(subsystem: subsystem, category: "ui")
    /// Camera, photo library and analysis.
    static let capture = Logger(subsystem: subsystem, category: "capture")
}
