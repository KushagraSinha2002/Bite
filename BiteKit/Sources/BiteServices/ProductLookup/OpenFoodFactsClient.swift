import BiteDomain
import Foundation
import OSLog

/// Looks up packaged products in Open Food Facts, API v3, read only (ADR-007).
///
/// - Every request sends the User-Agent Open Food Facts requires.
/// - No automatic retries: the read limit is 15 product requests per minute per user.
/// - Products and "not found" answers are cached in memory for 10 minutes. Network
///   failures are not cached, so trying again works once the connection is back.
public actor OpenFoodFactsClient: ProductLookup {
    /// Where and how to call the API.
    public struct Configuration: Sendable {
        /// The API host.
        public var baseURL: URL
        /// The User-Agent: `Bite/<version> (<contact email>)`.
        public var userAgent: String
        /// How long one request may take before it counts as unavailable.
        public var timeout: TimeInterval
        /// How long a product or "not found" answer is reused.
        public var cacheLifetime: TimeInterval

        /// Creates a configuration for the production API.
        public init(
            appVersion: String,
            contact: String,
            baseURL: URL = URL(string: "https://world.openfoodfacts.org") ?? URL(filePath: "/"),
            timeout: TimeInterval = 8,
            cacheLifetime: TimeInterval = 600
        ) {
            self.baseURL = baseURL
            self.userAgent = "Bite/\(appVersion) (\(contact))"
            self.timeout = timeout
            self.cacheLifetime = cacheLifetime
        }
    }

    private struct CacheEntry {
        let result: Result<ProductRecord, AnalysisError>
        let storedAt: Date
    }

    static let fields = [
        "product_name", "brands", "nutriments", "serving_size", "serving_quantity",
        "serving_quantity_unit", "product_quantity_unit",
    ]

    private let configuration: Configuration
    private let transport: any HTTPTransport
    private let now: @Sendable () -> Date
    private let log = Logger(subsystem: "com.kushagrasinha.Bite", category: "products")
    private var cache: [String: CacheEntry] = [:]

    /// Creates a client.
    ///
    /// - Parameters:
    ///   - configuration: The API host and identity.
    ///   - transport: Sends requests; an ephemeral `URLSession` unless a test injects one.
    ///   - now: The clock used for cache expiry.
    public init(
        configuration: Configuration,
        transport: (any HTTPTransport)? = nil,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.configuration = configuration
        self.transport = transport ?? Self.makeSession(timeout: configuration.timeout)
        self.now = now
    }

    /// The product for `barcode`, from the cache or the network.
    public func product(for barcode: Barcode) async throws(AnalysisError) -> ProductRecord {
        let code = barcode.lookupCode
        if let entry = cache[code], now().timeIntervalSince(entry.storedAt) < configuration.cacheLifetime {
            return try entry.result.get()
        }

        let result = await fetch(code: code, barcode: barcode)
        switch result {
        case .success, .failure(.productNotFound):
            cache[code] = CacheEntry(result: result, storedAt: now())
        case .failure:
            break
        }
        return try result.get()
    }

    // MARK: Private

    private func fetch(code: String, barcode: Barcode) async -> Result<ProductRecord, AnalysisError> {
        guard !Task.isCancelled else { return .failure(.cancelled) }
        var request = URLRequest(url: url(for: code), timeoutInterval: configuration.timeout)
        request.setValue(configuration.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.send(request)
        } catch {
            let mapped = Self.analysisError(for: error)
            log.info("Product lookup failed: \(String(describing: error), privacy: .public)")
            return .failure(mapped)
        }

        switch response.statusCode {
        case 200, 404:
            do {
                return .success(try OpenFoodFactsMapping.record(from: data, barcode: barcode))
            } catch {
                return .failure(error)
            }
        default:
            log.info("Product lookup returned HTTP \(response.statusCode, privacy: .public)")
            return .failure(.serviceUnavailable)
        }
    }

    private func url(for code: String) -> URL {
        configuration.baseURL
            .appending(path: "api/v3/product/\(code)", directoryHint: .notDirectory)
            .appending(queryItems: [URLQueryItem(name: "fields", value: Self.fields.joined(separator: ","))])
    }

    static func analysisError(for error: any Error) -> AnalysisError {
        if error is CancellationError {
            return .cancelled
        }
        guard let urlError = error as? URLError else { return .serviceUnavailable }
        switch urlError.code {
        case .cancelled:
            return .cancelled
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
            .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .offline
        default:
            return .serviceUnavailable
        }
    }

    private static func makeSession(timeout: TimeInterval) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }
}
