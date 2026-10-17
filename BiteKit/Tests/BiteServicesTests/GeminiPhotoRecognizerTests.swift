import BiteDomain
import CoreGraphics
import Foundation
import Synchronization
import Testing

@testable import BiteServices

final class RecordingTransport: HTTPTransport, @unchecked Sendable {
    var status = 200
    var body = Data()
    var error: URLError?
    private(set) var requests: [URLRequest] = []

    func send(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let error { throw error }
        let response = HTTPURLResponse(
            url: request.url ?? URL(filePath: "/"), statusCode: status, httpVersion: nil, headerFields: nil)
        return (body, response ?? HTTPURLResponse())
    }
}

struct GeminiPhotoRecognizerTests {
    private let catalog: FoodCatalog
    private let configuration = GeminiPhotoRecognizer.Configuration(
        functionURL: URL(string: "https://example.supabase.co/functions/v1/recognize-meal")!,
        publishableKey: "sb_publishable_test",
        installID: "install-1"
    )

    init() throws {
        catalog = try FoodCatalog.bundled()
    }

    @Test func catalogMatchUsesUSDAValuesAndCountedPortion() throws {
        let plate = GeminiPhotoRecognizer.Plate(items: [
            .init(
                name: "chapati", catalogName: "Roti", count: 2, grams: 90, certainty: "certain",
                per100: Nutrition(calories: 1, protein: 1, carbohydrates: 1, fat: 1), group: .indian)
        ])
        let foods = GeminiPhotoRecognizer.foods(in: plate, catalog: catalog)
        #expect(foods.count == 1)
        #expect(foods[0].food.id == "roti")
        #expect(foods[0].servings == 2)
        #expect(foods[0].portionSource == .count)
        #expect(foods[0].isCatalogFood)
        #expect(foods[0].identityScore == 0.9)
        #expect(foods[0].food.per100.calories == catalog.food(id: "roti")?.per100.calories)
        #expect(
            MealItem(recognized: foods[0], position: 0, identity: Confidence(0.9), portion: Confidence(0.5)).provenance
                == .estimate)
    }

    @Test func gramsBecomeQuarterServingsWhenNotCounted() throws {
        let dal = try #require(catalog.food(id: "dal"))
        let plate = GeminiPhotoRecognizer.Plate(items: [
            .init(
                name: "Dal", grams: dal.typicalServing.amount * 1.5, certainty: "likely",
                per100: Nutrition(calories: 9, protein: 1, carbohydrates: 1, fat: 1), group: .indian)
        ])
        let foods = GeminiPhotoRecognizer.foods(in: plate, catalog: catalog)
        #expect(foods[0].food.id == "dal")
        #expect(foods[0].servings == 1.5)
        #expect(foods[0].portionSource == .typical)
        #expect(abs(foods[0].identityScore - 0.7) < 1e-9)
    }

    @Test func unknownFoodKeepsGeminiEstimate() {
        let plate = GeminiPhotoRecognizer.Plate(items: [
            .init(
                name: "Kerala fish moilee", grams: 220, certainty: "unsure",
                per100: Nutrition(calories: 140, protein: 12, carbohydrates: 4, fat: 8), group: .indian)
        ])
        let foods = GeminiPhotoRecognizer.foods(in: plate, catalog: catalog)
        #expect(foods.count == 1)
        #expect(foods[0].food.id == "ai-kerala-fish-moilee")
        #expect(!foods[0].isCatalogFood)
        #expect(foods[0].food.per100.calories == 140)
        #expect(foods[0].food.source == "Gemini estimate")
        #expect(foods[0].serving.amount == 220)
        #expect(foods[0].identityScore == 0.4)
        #expect(
            MealItem(recognized: foods[0], position: 0, identity: Confidence(0.4), portion: Confidence(0.4)).provenance
                == .modelEstimate)
    }

    @Test func recognizeSendsKeyAndInstallHeaders() async throws {
        let transport = RecordingTransport()
        transport.body = try JSONEncoder().encode(
            GeminiPhotoRecognizer.Plate(items: [
                .init(
                    name: "Roti", count: 1, certainty: "certain", per100: Nutrition(calories: 299), group: .indian)
            ]))
        let recognizer = GeminiPhotoRecognizer(
            catalog: catalog, configuration: configuration, transport: transport)
        let foods = try await recognizer.recognize(pixel())
        #expect(foods[0].food.id == "roti")
        let request = transport.requests.first
        #expect(request?.value(forHTTPHeaderField: "apikey") == "sb_publishable_test")
        #expect(request?.value(forHTTPHeaderField: "X-Bite-Install") == "install-1")
    }

    @Test func httpStatusesMapToAnalysisErrors() async throws {
        let transport = RecordingTransport()
        transport.status = 429
        let recognizer = GeminiPhotoRecognizer(
            catalog: catalog, configuration: configuration, transport: transport)
        await #expect(throws: AnalysisError.dailyLimitReached) { try await recognizer.recognize(pixel()) }

        transport.status = 502
        await #expect(throws: AnalysisError.serviceUnavailable) { try await recognizer.recognize(pixel()) }

        transport.error = URLError(.notConnectedToInternet)
        await #expect(throws: AnalysisError.offline) { try await recognizer.recognize(pixel()) }
    }

    @Test func switchedOffThrowsUnavailable() async throws {
        let recognizer = GeminiPhotoRecognizer(
            catalog: catalog, configuration: configuration, transport: RecordingTransport(), isEnabled: { false })
        await #expect(throws: AnalysisError.serviceUnavailable) { try await recognizer.recognize(pixel()) }
    }

    @Test func fallbackUsesOnDeviceWhenPrimaryIsOffOrOffline() async throws {
        let dal = try #require(catalog.food(id: "dal"))
        let named = RecognizedFood(
            food: dal, servings: 1, serving: dal.typicalServing, portionSource: .typical, identityScore: 0.8,
            recognizer: .onDeviceModel)
        let offline = FallbackPhotoRecognizer(
            primary: FailingPhotoRecognizer(error: .offline), fallback: FixedPhotoRecognizer(foods: [named]))
        #expect(try await offline.recognize(pixel()).map(\.food.id) == ["dal"])

        let off = FallbackPhotoRecognizer(
            primary: FailingPhotoRecognizer(error: .noFoodDetected), fallback: FixedPhotoRecognizer(foods: [named]),
            isPrimaryEnabled: { false })
        #expect(try await off.recognize(pixel()).map(\.food.id) == ["dal"])
    }

    @Test func fallbackSurfacesDailyLimit() async throws {
        let recognizer = FallbackPhotoRecognizer(
            primary: FailingPhotoRecognizer(error: .dailyLimitReached),
            fallback: FixedPhotoRecognizer(foods: []))
        await #expect(throws: AnalysisError.dailyLimitReached) { try await recognizer.recognize(pixel()) }
    }

    private func pixel() -> CGImage {
        let space = CGColorSpaceCreateDeviceRGB()
        var bytes: [UInt8] = [255, 255, 255, 255]
        let context = CGContext(
            data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        return context!.makeImage()!
    }
}

private struct FailingPhotoRecognizer: PhotoRecognizing {
    let error: AnalysisError
    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] { throw error }
}

private struct FixedPhotoRecognizer: PhotoRecognizing {
    let foods: [RecognizedFood]
    func recognize(_ image: CGImage) async throws(AnalysisError) -> [RecognizedFood] { foods }
}
