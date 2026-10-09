import Foundation
import Testing

/// Polls `condition` until it holds or `timeout` passes.
func waitUntil(timeout: Duration = .seconds(2), _ condition: () async -> Bool) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now.advanced(by: timeout)
    while await !condition() {
        guard clock.now < deadline else {
            Issue.record("Timed out waiting for condition")
            return
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}
