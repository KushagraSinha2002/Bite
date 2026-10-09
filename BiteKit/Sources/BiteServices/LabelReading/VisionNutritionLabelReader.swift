import BiteDomain
import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Reads nutrition labels on-device with Vision, offline (PRD CAP-6, ADR-008).
///
/// Two passes run, and the reading with more values wins:
/// - `RecognizeDocumentsRequest`, whose table cells keep label rows together on clean labels;
/// - `RecognizeTextRequest`, whose lines are grouped into rows by position after
///   straightening a tilted photo. This copes with labels that have no grid lines.
///
/// ``NutritionLabelParser`` does the reading. A lone "0" in a cell is often not recognised;
/// such fields are reported as missing, never assumed.
public struct VisionNutritionLabelReader: NutritionLabelReading {
    /// Creates a reader.
    public init() {}

    /// Reads the label in `imageData`.
    public func readLabel(_ imageData: Data) async throws(AnalysisError) -> LabelReading {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
            CGImageSourceGetCount(source) > 0
        else {
            throw .imageUnreadable
        }
        async let document = documentRows(in: imageData)
        async let text = textRows(in: imageData, imageSize: Self.orientedSize(of: source))
        let readings = [NutritionLabelParser.parse(await document), NutritionLabelParser.parse(await text)]
        if Task.isCancelled {
            throw .cancelled
        }
        guard let best = readings.compactMap(\.self).max(by: { Self.score($0) < Self.score($1) }) else {
            throw .labelUnreadable
        }
        return LabelReading(facts: best)
    }

    /// How much a reading found: values per column, minus missing fields, plus a serving size.
    static func score(_ facts: NutritionFacts) -> Int {
        let columns = [facts.per100, facts.perServing].compactMap(\.self).count
        return columns * (Nutrition.Field.allCases.count - facts.missingFields.count)
            + (facts.servingAmount == nil ? 0 : 1)
    }

    // MARK: Passes

    /// Table rows, cells joined in column order, followed by the document's other lines.
    private func documentRows(in imageData: Data) async -> [String] {
        guard let observations = try? await RecognizeDocumentsRequest().perform(on: imageData) else { return [] }
        return observations.flatMap { observation in
            let document = observation.document
            let tableRows = document.tables.flatMap { table in
                table.rows.map { cells in
                    cells.sorted { $0.columnRange.lowerBound < $1.columnRange.lowerBound }
                        .map(\.content.text.transcript)
                        .joined(separator: " ")
                }
            }
            return tableRows + document.text.transcript.components(separatedBy: .newlines)
        }
    }

    private func textRows(in imageData: Data, imageSize: CGSize) async -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        guard let observations = try? await request.perform(on: imageData) else { return [] }
        let lines = observations.map { observation in
            LabelLine(
                text: observation.transcript,
                topLeft: observation.topLeft.cgPoint,
                topRight: observation.topRight.cgPoint,
                bottomLeft: observation.bottomLeft.cgPoint
            )
        }
        return LabelLine.rows(from: lines, imageSize: imageSize)
    }

    /// The image size after its EXIF orientation, the space Vision's coordinates are in.
    private static func orientedSize(of source: CGImageSource) -> CGSize {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let width = properties[kCGImagePropertyPixelWidth] as? CGFloat ?? 1
        let height = properties[kCGImagePropertyPixelHeight] as? CGFloat ?? 1
        let orientation = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
        return (5...8).contains(orientation)
            ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }
}

/// One recognised line, with corners in Vision's normalised, lower-left-origin space.
struct LabelLine {
    let text: String
    let topLeft: CGPoint
    let topRight: CGPoint
    let bottomLeft: CGPoint

    /// Groups lines into label rows, top to bottom, each row's lines left to right.
    ///
    /// Lines are first rotated by the text angle, so a photo taken at a slight tilt still puts
    /// a nutrient and its values on one row. Vision gives short lines such as "445" an
    /// upright box, so the angle comes from the longest lines only.
    static func rows(from lines: [LabelLine], imageSize: CGSize) -> [String] {
        func pixels(_ point: CGPoint) -> CGPoint {
            CGPoint(x: point.x * imageSize.width, y: point.y * imageSize.height)
        }
        let baselines = lines.map { line in
            let start = pixels(line.topLeft)
            let end = pixels(line.topRight)
            return (length: hypot(end.x - start.x, end.y - start.y), angle: atan2(end.y - start.y, end.x - start.x))
        }
        let longest = baselines.map(\.length).max() ?? 0
        let angles = baselines.filter { $0.length >= longest / 2 }.map(\.angle).sorted()
        let angle = angles.isEmpty ? 0 : angles[angles.count / 2]
        let (sine, cosine) = (sin(-angle), cos(-angle))

        struct Placed {
            let text: String
            let x: CGFloat
            let y: CGFloat
            let height: CGFloat
        }
        let placed = lines.map { line in
            let topLeft = pixels(line.topLeft)
            let bottomLeft = pixels(line.bottomLeft)
            let topRight = pixels(line.topRight)
            let center = CGPoint(x: (topRight.x + bottomLeft.x) / 2, y: (topRight.y + bottomLeft.y) / 2)
            return Placed(
                text: line.text,
                x: topLeft.x * cosine - topLeft.y * sine,
                y: center.x * sine + center.y * cosine,
                height: hypot(topLeft.x - bottomLeft.x, topLeft.y - bottomLeft.y)
            )
        }
        .sorted { $0.y > $1.y }

        var rows: [[Placed]] = []
        for line in placed {
            if let last = rows.last?.last, abs(last.y - line.y) < min(last.height, line.height) / 2 {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        return rows.map { row in row.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }
}
