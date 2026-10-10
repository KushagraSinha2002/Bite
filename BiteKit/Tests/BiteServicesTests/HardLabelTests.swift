import BiteDomain
import CoreImage
import Foundation
import Testing

@testable import BiteServices

/// Label photos taken badly: rendered fixtures turned, dimmed, blurred or bent, then read with
/// real Vision OCR. A hard photo may be unreadable or miss fields, but any value it does
/// read must be right, or fail the Atwater check so the editor warns.
struct HardLabelTests {
    enum Condition: String, CaseIterable, Sendable {
        case upsideDown, tilted, angled, curved, dim, blurred

        func apply(to image: CIImage) -> CIImage {
            let extent = image.extent
            let centre = CIVector(x: extent.midX, y: extent.midY)
            switch self {
            case .upsideDown:
                return image.transformed(by: CGAffineTransform(rotationAngle: .pi))
            case .tilted:
                return image.transformed(by: CGAffineTransform(rotationAngle: .pi / 9))
            case .angled:
                let inset = extent.width * 0.12
                return image.applyingFilter(
                    "CIPerspectiveTransform",
                    parameters: [
                        "inputTopLeft": CIVector(x: extent.minX + inset, y: extent.maxY - inset / 2),
                        "inputTopRight": CIVector(x: extent.maxX, y: extent.maxY),
                        "inputBottomLeft": CIVector(x: extent.minX + inset, y: extent.minY + inset / 2),
                        "inputBottomRight": CIVector(x: extent.maxX, y: extent.minY),
                    ])
            case .curved:
                return image.applyingFilter(
                    "CIBumpDistortionLinear",
                    parameters: [
                        kCIInputCenterKey: centre, kCIInputRadiusKey: extent.width / 2,
                        kCIInputAngleKey: Double.pi / 2, kCIInputScaleKey: 0.35,
                    ])
            case .dim:
                let noise = CIFilter(name: "CIRandomGenerator")?.outputImage?
                    .applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0.08)])
                    .cropped(to: extent)
                let dark = image.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: -2.2])
                    .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 0.6])
                return noise.map { $0.composited(over: dark) } ?? dark
            case .blurred:
                return image.clampedToExtent().applyingGaussianBlur(sigma: 2.5).cropped(to: extent)
            }
        }
    }

    enum Outcome: Equatable {
        case correct, partial, unreadable, warned
        case wrong(String)
    }

    /// Labels a phone meets on real packs: an FSSAI table, a bottle per 100 mL, a bilingual
    /// carton and a dense full panel.
    static let labelIDs = [
        "01-glucose-biscuit-fssai", "06-cola-per-100-ml", "15-buttermilk-bilingual-ml", "20-masala-noodles-full",
    ]

    static let cases: [(String, Condition)] = labelIDs.flatMap { id in Condition.allCases.map { (id, $0) } }

    @Test(arguments: cases)
    func hardPhotoIsReadRightOrNotAtAll(_ id: String, _ condition: Condition) async throws {
        let fixture = try #require(LabelFixtureTests.fixtures.first { $0.id == id })
        let url = try #require(
            Bundle.module.url(forResource: id, withExtension: "png", subdirectory: "Fixtures/Labels"))
        let image = try #require(CIImage(contentsOf: url))
        let photo = try #require(Self.png(condition.apply(to: image)))

        let outcome: Outcome
        do {
            let reading = try await VisionNutritionLabelReader().readLabel(photo)
            outcome = Self.judge(reading.facts, against: fixture.expected)
        } catch {
            outcome = .unreadable
        }
        print("HARD-LABEL \(id) \(condition.rawValue): \(outcome)")
        if case .wrong(let detail) = outcome {
            Issue.record("\(id) \(condition.rawValue) read wrong values without a warning: \(detail)")
        }
    }

    static func judge(_ facts: NutritionFacts, against expected: LabelFixtureTests.Fixture.Expected) -> Outcome {
        let missing = Set(facts.missingFields.map(\.rawValue))
        let columns = [(facts.per100, expected.per100), (facts.perServing, expected.perServing)]
        var anyMissing = false
        for (read, target) in columns {
            guard let read else {
                anyMissing = anyMissing || target != nil
                continue
            }
            if NutritionCheck.check(read) != .plausible { return .warned }
            guard let target else { return .wrong("an extra column \(read)") }
            let fields: [(Nutrition.Field, Double, Double)] = zip(
                [Nutrition.Field.calories, .protein, .carbohydrates, .fat],
                zip([read.calories, read.protein, read.carbohydrates, read.fat], target)
            ).map { ($0, $1.0, $1.1) }
            for (field, value, want) in fields {
                if missing.contains(field.rawValue) {
                    anyMissing = true
                } else if abs(value - want) > max(0.15, want * 0.02) {
                    return .wrong("\(field.rawValue) \(value) vs \(want) in \(read)")
                }
            }
        }
        if facts.per100 == nil && facts.perServing == nil { return .unreadable }
        return anyMissing ? .partial : .correct
    }

    private static func png(_ image: CIImage) -> Data? {
        let extent = image.extent.integral
        let flat = image.composited(over: CIImage(color: .white).cropped(to: extent))
        return CIContext().pngRepresentation(
            of: flat, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        )
    }
}
