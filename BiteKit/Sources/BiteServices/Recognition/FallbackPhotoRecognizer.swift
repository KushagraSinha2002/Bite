import BiteDomain
import CoreGraphics
import Foundation

/// Tries a primary photo recognizer, then a fallback when the primary is off, offline
/// or unavailable.
public struct FallbackPhotoRecognizer: PhotoRecognizing {
    private let primary: (any PhotoRecognizing)?
    private let fallback: (any PhotoRecognizing)?
    private let isPrimaryEnabled: @Sendable () -> Bool

    /// Creates the recognizer. `isPrimaryEnabled` is read for each photo.
    public init(
        primary: (any PhotoRecognizing)?, fallback: (any PhotoRecognizing)?,
        isPrimaryEnabled: @escaping @Sendable () -> Bool = { true }
    ) {
        self.primary = primary
        self.fallback = fallback
        self.isPrimaryEnabled = isPrimaryEnabled
    }

    /// Foods from the primary recognizer, or the fallback when the primary cannot run.
    public func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        if isPrimaryEnabled(), let primary {
            do {
                return try await primary.recognize(image)
            } catch .offline, .serviceUnavailable {
                return try await fallbackRecognize(image)
            }
        }
        return try await fallbackRecognize(image)
    }

    /// Prepares both recognizers.
    public func prewarm() {
        primary?.prewarm()
        fallback?.prewarm()
    }

    private func fallbackRecognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] {
        guard let fallback else { throw .serviceUnavailable }
        return try await fallback.recognize(image)
    }
}
