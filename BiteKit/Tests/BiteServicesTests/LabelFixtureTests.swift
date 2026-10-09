import BiteDomain
import Foundation
import Testing

@testable import BiteServices

/// Runs every rendered label in `Fixtures/Labels` through real Vision OCR and the parser.
/// The images come from `scripts/render-label-fixtures.swift` and `labels.json`.
struct LabelFixtureTests {
    struct Fixture: Decodable, Sendable, CustomTestStringConvertible {
        struct Expected: Decodable, Sendable {
            let per100: [Double]?
            let perServing: [Double]?
            let servingAmount: Double?
            let unit: String
            let missing: [String]
            /// Fields printed on the label as a lone "0", which Vision doesn't recognise.
            /// The reader must report them missing rather than assume a value.
            let ocrMissing: [String]?
        }

        let id: String
        let expected: Expected

        var testDescription: String { id }
    }

    static let fixtures: [Fixture] = {
        guard
            let url = Bundle.module.url(forResource: "labels", withExtension: "json", subdirectory: "Fixtures/Labels"),
            let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? JSONDecoder().decode([Fixture].self, from: data)) ?? []
    }()

    @Test func twentyLabelsAreRecorded() {
        #expect(Self.fixtures.count == 20)
    }

    @Test(arguments: fixtures)
    func labelPhotoReadsExpectedValues(_ fixture: Fixture) async throws {
        let url = try #require(
            Bundle.module.url(forResource: fixture.id, withExtension: "png", subdirectory: "Fixtures/Labels"))
        let reading = try await VisionNutritionLabelReader().readLabel(Data(contentsOf: url))
        let facts = reading.facts

        expect(facts.per100, fixture.expected.per100, "per 100")
        expect(facts.perServing, fixture.expected.perServing, "per serving")
        #expect(facts.servingAmount == fixture.expected.servingAmount)
        #expect(facts.per100Unit.rawValue == fixture.expected.unit)
        #expect(
            Set(facts.missingFields.map(\.rawValue))
                == Set(fixture.expected.missing + (fixture.expected.ocrMissing ?? [])))
    }

    @Test func notAnImageIsUnreadable() async {
        await #expect(throws: AnalysisError.imageUnreadable) {
            try await VisionNutritionLabelReader().readLabel(Data("not an image".utf8))
        }
    }

    private func expect(_ nutrition: Nutrition?, _ expected: [Double]?, _ column: String) {
        guard let expected else {
            #expect(nutrition == nil, "\(column) should be absent")
            return
        }
        let values = [nutrition?.calories, nutrition?.protein, nutrition?.carbohydrates, nutrition?.fat]
        for (value, target) in zip(values, expected) {
            #expect(abs((value ?? .nan) - target) <= 0.15, "\(column): \(String(describing: value)) vs \(target)")
        }
    }
}
