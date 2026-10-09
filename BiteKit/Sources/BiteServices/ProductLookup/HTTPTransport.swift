import Foundation

/// Sends one HTTP request. The seam that lets tests run the Open Food Facts client offline.
public protocol HTTPTransport: Sendable {
    /// Sends `request` and returns the body and response. Throws `URLError` on transport failure.
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension URLSession: HTTPTransport {
    /// Sends `request` with `data(for:)`.
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return (data, http)
    }
}
