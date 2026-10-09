#!/usr/bin/env swift
// Renders the nutrition label fixtures used by BiteServicesTests from their JSON spec.
// Usage: swift scripts/render-label-fixtures.swift
// Reads and writes BiteKit/Tests/BiteServicesTests/Fixtures/Labels/.
import AppKit
import CoreText
import Foundation

struct Label: Decodable {
    let id: String
    let rows: [[String]]
    let rotation: Double?
    let style: String?
}

let folder = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .appending(path: "../BiteKit/Tests/BiteServicesTests/Fixtures/Labels")
    .standardized
let labels = try JSONDecoder().decode([Label].self, from: Data(contentsOf: folder.appending(path: "labels.json")))

let width: CGFloat = 1400
let rowHeight: CGFloat = 64
let margin: CGFloat = 48
let fonts = ["Helvetica", "Arial", "Avenir Next", "Futura"]
let devanagari = "Kohinoor Devanagari"

func attributed(_ text: String, size: CGFloat, fontName: String, bold: Bool, color: CGColor) -> NSAttributedString {
    let base = NSFont(name: fontName, size: size) ?? NSFont.systemFont(ofSize: size)
    let font = bold ? NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask) : base
    let string = NSMutableAttributedString(
        string: text,
        attributes: [.font: font, .foregroundColor: NSColor(cgColor: color) ?? .black]
    )
    // Devanagari runs need a font that has the glyphs.
    let scalars = Array(text.unicodeScalars)
    var index = 0
    for scalar in scalars {
        let length = String(scalar).utf16.count
        if (0x0900...0x097F).contains(scalar.value), let hindi = NSFont(name: devanagari, size: size) {
            string.addAttribute(.font, value: hindi, range: NSRange(location: index, length: length))
        }
        index += length
    }
    return string
}

for (number, label) in labels.enumerated() {
    let height = margin * 2 + rowHeight * CGFloat(label.rows.count)
    let lowContrast = label.style == "lowContrast"
    let background = lowContrast ? CGColor(red: 0.98, green: 0.94, blue: 0.84, alpha: 1) : CGColor.white
    let ink = lowContrast ? CGColor(red: 0.45, green: 0.42, blue: 0.38, alpha: 1) : CGColor.black
    let fontName = fonts[number % fonts.count]

    guard
        let context = CGContext(
            data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { fatalError("context") }
    context.setFillColor(background)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    if let rotation = label.rotation {
        context.translateBy(x: width / 2, y: height / 2)
        context.rotate(by: rotation * .pi / 180)
        context.translateBy(x: -width / 2, y: -height / 2)
    }

    let columnCount = label.rows.map(\.count).max() ?? 1
    let firstColumn = columnCount > 1 ? (width - 2 * margin) * 0.42 : width - 2 * margin
    let otherColumn = columnCount > 1 ? (width - 2 * margin - firstColumn) / CGFloat(columnCount - 1) : 0

    context.setStrokeColor(ink)
    context.setLineWidth(2)
    context.stroke(CGRect(x: margin - 12, y: margin - 8, width: width - 2 * margin + 24, height: height - 2 * margin + 16))

    for (rowIndex, row) in label.rows.enumerated() {
        let top = height - margin - CGFloat(rowIndex) * rowHeight
        let baseline = top - rowHeight * 0.68
        if rowIndex > 0 {
            context.move(to: CGPoint(x: margin - 12, y: top))
            context.addLine(to: CGPoint(x: width - margin + 12, y: top))
            context.strokePath()
        }
        let isTitle = rowIndex == 0 && row.count == 1
        for (columnIndex, cell) in row.enumerated() where !cell.isEmpty {
            let x = columnIndex == 0 ? margin : margin + firstColumn + otherColumn * CGFloat(columnIndex - 1)
            let line = CTLineCreateWithAttributedString(
                attributed(cell, size: isTitle ? 34 : 30, fontName: fontName, bold: isTitle || rowIndex == 1, color: ink))
            context.textPosition = CGPoint(x: x, y: baseline)
            CTLineDraw(line, context)
        }
    }

    guard let image = context.makeImage() else { fatalError("image") }
    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    try png?.write(to: folder.appending(path: "\(label.id).png"))
    print("Rendered \(label.id).png")
}
