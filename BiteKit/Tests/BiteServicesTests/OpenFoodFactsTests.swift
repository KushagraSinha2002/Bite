import BiteDomain
import BiteTestSupport
import Foundation
import Synchronization
import Testing

@testable import BiteServices

/// Serves recorded Open Food Facts responses from `Fixtures/OpenFoodFacts/<code>.json`.
actor FixtureTransport: HTTPTransport {
    private var failure: URLError?
    private var statusOverride: Int?
    private(set) var requests: [URLRequest] = []

    func fail(with error: URLError?) {
        failure = error
    }

    func respond(withStatus status: Int?) {
        statusOverride = status
    }

    func send(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let failure {
            throw failure
        }
        let code = request.url?.lastPathComponent ?? ""
        let url = Bundle.module.url(forResource: code, withExtension: "json", subdirectory: "Fixtures/OpenFoodFacts")
        let data = url.flatMap { try? Data(contentsOf: $0) } ?? Data()
        let status = statusOverride ?? (data.isEmpty || code == "8900000000005" ? 404 : 200)
        let response = HTTPURLResponse(
            url: request.url ?? URL(filePath: "/"), statusCode: status, httpVersion: nil, headerFields: nil)
        return (data, response ?? HTTPURLResponse())
    }
}

/// What a recorded product should map to. Values are calories, protein, carbohydrates, fat.
struct ProductExpectation: Sendable, CustomTestStringConvertible {
    let code: String
    let displayName: String
    let per100: [Double]?
    let perServing: [Double]?
    let servingAmount: Double?
    var unit: Portion.Unit = .gram
    var missing: Set<Nutrition.Field> = []
    var plausible = true

    var testDescription: String { "\(code) \(displayName)" }
}

struct OpenFoodFactsMappingTests {
    static let products: [ProductExpectation] = [
        // India
        .init(
            code: "8901719134845", displayName: "Parle-G Biscuit", per100: [448, 7, 78.4, 11.8],
            perServing: [67.2, 1.05, 11.8, 1.77], servingAmount: 15),
        .init(
            code: "8901719134852", displayName: "Parle G biscuit", per100: [3.4, 6.9, 77.3, 13], perServing: nil,
            servingAmount: nil, plausible: false),
        .init(
            code: "8901063139329", displayName: "Britannia Bourbon", per100: [492, 4.7, 73.4, 19.9],
            perServing: [49.2, 0.47, 7.34, 1.99], servingAmount: 10),
        .init(
            code: "8906010500764", displayName: "Balaji wafers chataka pataka", per100: [514, 7, 63.3, 25],
            perServing: [154, 2.1, 19, 7.5], servingAmount: 30),
        .init(
            code: "8901063093522", displayName: "Britannia Good Day - Cashew Cookies", per100: [512, 7, 67, 24],
            perServing: [76.8, 1.05, 10.1, 3.6], servingAmount: 15),
        .init(
            code: "8901058017687", displayName: "Maggi", per100: [384, 8.2, 59.4, 12.5],
            perServing: [269, 5.74, 41.6, 8.75], servingAmount: 70),
        .init(
            code: "8901063162914", displayName: "Britannia Marie Gold Biscuit", per100: [445, 7.9, 79.5, 10.6],
            perServing: [66.8, 1.19, 11.9, 1.59], servingAmount: 15),
        .init(
            code: "8901764042911", displayName: "Thums up", per100: [39, 0, 9.7, 0], perServing: [78, 0, 19.4, 0],
            servingAmount: 200, unit: .milliliter),
        .init(
            code: "8901491100519", displayName: "Kurkure", per100: [557, 6, 57.7, 33.7],
            perServing: [111, 1.2, 11.5, 6.74], servingAmount: 20),
        .init(
            code: "8901262010016", displayName: "Amul Pasteurized Butter", per100: [714.28571, 0, 0, 78.57143],
            perServing: [714, 0, 0, 78.6], servingAmount: 100),
        .init(
            code: "8901262200196", displayName: "Amul Masti Spiced Buttermilk 200ml", per100: [28.5, 1.5, 1.8, 1.5],
            perServing: [57, 3, 3.6, 3], servingAmount: 200, unit: .milliliter),
        .init(
            code: "8901030897542", displayName: "Kissan fresh tomato", per100: [133, 1.1, 31, 0.4],
            perServing: [20, 0.165, 4.65, 0.06], servingAmount: 15),
        .init(
            code: "8901719135248", displayName: "Parle Krackjack", per100: [489, 6.8, 70.5, 19.9],
            perServing: [489, 6.8, 70.5, 19.9], servingAmount: 100),
        .init(
            code: "8906010500023", displayName: "Balaji POTATO WAFERS", per100: [132.41, 7.7, 53.4, 32.9],
            perServing: nil, servingAmount: nil, plausible: false),
        .init(
            code: "8901595862962", displayName: "Ching's Secret Schezwan Chutney", per100: [108.51, 0, 20, 2],
            perServing: [21.7, 0, 4, 0.4], servingAmount: 20),
        // Elsewhere
        .init(
            code: "3017620425035", displayName: "Nutella", per100: [539, 6.3, 57.5, 30.9], perServing: nil,
            servingAmount: 33),
        .init(
            code: "5449000000996", displayName: "Coca-Cola Original",
            per100: [42.4, 0, 10.6, 0], perServing: [140, 0, 35, 0], servingAmount: 330, unit: .milliliter),
        .init(
            code: "7622202225512", displayName: "Cadbury Original Oreo", per100: [483, 5.2, 71.9, 19.6],
            perServing: [80.7, 0.868, 12, 3.27], servingAmount: 16.7),
        .init(
            code: "5000108478119", displayName: "Quaker White Oats", per100: [374, 11, 60, 8],
            perServing: [150, 4.4, 24, 3.2], servingAmount: 40),
        .init(
            code: "90162602", displayName: "Red Bull Energy Drink", per100: [46.37, 0, 11, 0],
            perServing: [115.92, 0, 27.5, 0], servingAmount: 250, unit: .milliliter),
        .init(
            code: "7613035833272", displayName: "Nestlé Perrier", per100: nil, perServing: nil, servingAmount: nil,
            missing: Set(Nutrition.Field.allCases)),
    ]

    private func record(_ code: String) throws -> ProductRecord {
        let url = try #require(
            Bundle.module.url(forResource: code, withExtension: "json", subdirectory: "Fixtures/OpenFoodFacts"))
        let barcode = try #require(Barcode(code))
        return try OpenFoodFactsMapping.record(from: Data(contentsOf: url), barcode: barcode)
    }

    private func expectValues(_ nutrition: Nutrition?, _ expected: [Double]?, tolerance: Double = 0.05) {
        guard let expected else {
            #expect(nutrition == nil)
            return
        }
        let values = [nutrition?.calories, nutrition?.protein, nutrition?.carbohydrates, nutrition?.fat]
        for (value, target) in zip(values, expected) {
            #expect(abs((value ?? .nan) - target) <= tolerance, "\(String(describing: value)) vs \(target)")
        }
    }

    @Test func recordedSetCoversTwentyProductsMostlyIndian() {
        #expect(Self.products.count >= 20)
        #expect(Self.products.filter { $0.code.hasPrefix("890") }.count >= 10)
    }

    @Test(arguments: products)
    func recordedProductMapsToExpectedFacts(_ product: ProductExpectation) throws {
        let record = try record(product.code)

        #expect(record.displayName == product.displayName)
        expectValues(record.facts.per100, product.per100)
        expectValues(record.facts.perServing, product.perServing)
        #expect(record.facts.servingAmount == product.servingAmount)
        #expect(record.facts.per100Unit == product.unit)
        #expect(record.facts.missingFields == product.missing)
        if let defaultNutrition = record.facts.defaultPortion().nutrition {
            #expect((NutritionCheck.check(defaultNutrition) == .plausible) == product.plausible)
        }
    }

    @Test func notFoundResponseThrowsProductNotFound() throws {
        #expect(throws: AnalysisError.productNotFound) { try record("8900000000005") }
    }

    @Test func garbageThrowsServiceUnavailable() throws {
        let barcode = try #require(Barcode("8901719134845"))
        #expect(throws: AnalysisError.serviceUnavailable) {
            try OpenFoodFactsMapping.record(from: Data("<html>".utf8), barcode: barcode)
        }
    }

    @Test func numbersSentAsStringsAreRead() throws {
        let json = """
            {"status": "success", "product": {"product_name": "Chai", "serving_quantity": "150",
            "nutriments": {"energy-kcal_100g": "40", "proteins_100g": "1,5", "carbohydrates_100g": 6, "fat_100g": 1}}}
            """
        let barcode = try #require(Barcode("8901719134845"))
        let record = try OpenFoodFactsMapping.record(from: Data(json.utf8), barcode: barcode)

        #expect(record.facts.per100 == Nutrition(calories: 40, protein: 1.5, carbohydrates: 6, fat: 1))
        #expect(record.facts.servingAmount == 150)
    }

    @Test func recordWithNoNameAndNoValuesIsNotFound() throws {
        let barcode = try #require(Barcode("8901719134845"))
        #expect(throws: AnalysisError.productNotFound) {
            try OpenFoodFactsMapping.record(
                from: Data(#"{"status": "success", "product": {"product_name": ""}}"#.utf8), barcode: barcode)
        }
    }
}

struct OpenFoodFactsClientTests {
    private let transport = FixtureTransport()
    private let clock = TestClock()
    private let client: OpenFoodFactsClient
    private let parleG = Barcode("8901719134845")

    init() {
        let clock = clock
        client = OpenFoodFactsClient(
            configuration: .init(appVersion: "0.2.0", contact: "dev@example.com"),
            transport: transport,
            now: { clock.now }
        )
    }

    @Test func requestUsesV3MinimalFieldsAndUserAgent() async throws {
        _ = try await client.product(for: try #require(parleG))

        let request = try #require(await transport.requests.first)
        let url = try #require(request.url)
        #expect(url.path() == "/api/v3/product/8901719134845")
        #expect(url.query()?.contains("fields=product_name,brands,nutriments") == true)
        #expect(request.value(forHTTPHeaderField: "User-Agent") == "Bite/0.2.0 (dev@example.com)")
        #expect(request.timeoutInterval == 8)
    }

    @Test func productsAreCachedForTenMinutes() async throws {
        let barcode = try #require(parleG)
        let first = try await client.product(for: barcode)
        clock.advance(by: 599)
        let second = try await client.product(for: barcode)
        #expect(first == second)
        #expect(await transport.requests.count == 1)

        clock.advance(by: 2)
        _ = try await client.product(for: barcode)
        #expect(await transport.requests.count == 2)
    }

    @Test func notFoundIsCachedToo() async throws {
        let barcode = try #require(Barcode("8900000000005"))
        for _ in 0..<2 {
            await #expect(throws: AnalysisError.productNotFound) { try await client.product(for: barcode) }
        }
        #expect(await transport.requests.count == 1)
    }

    @Test func offlineIsReportedAndNotCached() async throws {
        let barcode = try #require(parleG)
        await transport.fail(with: URLError(.notConnectedToInternet))
        await #expect(throws: AnalysisError.offline) { try await client.product(for: barcode) }

        await transport.fail(with: nil)
        _ = try await client.product(for: barcode)
        #expect(await transport.requests.count == 2)
    }

    @Test(arguments: [429, 500, 503])
    func rateLimitsAndOutagesAreUnavailableWithoutRetry(status: Int) async throws {
        await transport.respond(withStatus: status)
        await #expect(throws: AnalysisError.serviceUnavailable) { try await client.product(for: try #require(parleG)) }
        #expect(await transport.requests.count == 1)
    }

    @Test func transportErrorsMapToAnalysisErrors() {
        #expect(OpenFoodFactsClient.analysisError(for: URLError(.timedOut)) == .serviceUnavailable)
        #expect(OpenFoodFactsClient.analysisError(for: URLError(.networkConnectionLost)) == .offline)
        #expect(OpenFoodFactsClient.analysisError(for: URLError(.cancelled)) == .cancelled)
        #expect(OpenFoodFactsClient.analysisError(for: CancellationError()) == .cancelled)
        #expect(OpenFoodFactsClient.analysisError(for: FakeError()) == .serviceUnavailable)
    }
}

/// A clock tests move by hand.
final class TestClock: Sendable {
    private let storage = Mutex(Date(timeIntervalSince1970: 1_791_500_000))

    var now: Date { storage.withLock { $0 } }

    func advance(by seconds: TimeInterval) {
        storage.withLock { $0.addTimeInterval(seconds) }
    }
}
