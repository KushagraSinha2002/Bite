import Foundation

/// A retail product barcode, normalised to a 13-digit GTIN.
///
/// EAN-13, EAN-8, UPC-A and UPC-E codes for the same product compare equal after
/// normalisation. Codes with a wrong check digit are rejected, which filters out most
/// camera misreads.
public struct Barcode: Hashable, Sendable, Codable, CustomStringConvertible {
    /// The barcode symbology a scanner reported, used to tell 8-digit EAN-8 from UPC-E.
    public enum Symbology: Sendable {
        /// EAN-13 (13 digits).
        case ean13
        /// EAN-8 (8 digits).
        case ean8
        /// UPC-A (12 digits).
        case upcA
        /// UPC-E (8 digits including number system and check digit).
        case upcE
        /// Unknown; inferred from the length. Eight digits are treated as EAN-8.
        case unknown
    }

    /// The 13-digit GTIN, zero-padded on the left.
    public let gtin13: String

    /// Normalises and validates `rawValue`. Spaces and hyphens are ignored.
    ///
    /// - Returns: `nil` when the code has an unsupported length, non-digits, or a wrong
    ///   check digit.
    public init?(_ rawValue: String, symbology: Symbology = .unknown) {
        let digits = rawValue.filter { $0 != " " && $0 != "-" }
        guard !digits.isEmpty, digits.allSatisfy(\.isASCIIDigit) else { return nil }

        let expanded: String
        switch (digits.count, symbology) {
        case (8, .upcE):
            guard let upcA = Self.expandUPCE(digits) else { return nil }
            expanded = upcA
        case (8, _), (12, _), (13, _):
            expanded = digits
        case (14, _) where digits.hasPrefix("0"):
            expanded = String(digits.dropFirst())
        default:
            return nil
        }
        guard Self.hasValidCheckDigit(expanded) else { return nil }
        gtin13 = String(repeating: "0", count: 13 - expanded.count) + expanded
    }

    /// The code as Open Food Facts stores it: leading zeros removed, then padded to
    /// 8 digits for short codes or 13 digits otherwise.
    public var lookupCode: String {
        let trimmed = gtin13.drop { $0 == "0" }
        let length = trimmed.count <= 8 ? 8 : 13
        return String(repeating: "0", count: max(length - trimmed.count, 0)) + trimmed
    }

    /// The normalised 13-digit code.
    public var description: String {
        gtin13
    }

    /// Whether the last digit of `code` is the GS1 check digit of the others.
    static func hasValidCheckDigit(_ code: String) -> Bool {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == code.count, let check = digits.last, digits.count >= 2 else { return false }
        let body = digits.dropLast()
        let sum = body.reversed().enumerated().reduce(0) { total, element in
            total + element.element * (element.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - sum % 10) % 10 == check
    }

    /// Expands an 8-digit UPC-E code (number system, six digits, check digit) to UPC-A.
    static func expandUPCE(_ code: String) -> String? {
        let digits = Array(code)
        guard digits.count == 8, digits[0] == "0" || digits[0] == "1" else { return nil }
        let numberSystem = digits[0]
        let middle = Array(digits[1...6])
        let check = digits[7]
        let body: [Character]
        switch middle[5] {
        case "0", "1", "2":
            body = [middle[0], middle[1], middle[5], "0", "0", "0", "0", middle[2], middle[3], middle[4]]
        case "3":
            body = [middle[0], middle[1], middle[2], "0", "0", "0", "0", "0", middle[3], middle[4]]
        case "4":
            body = [middle[0], middle[1], middle[2], middle[3], "0", "0", "0", "0", "0", middle[4]]
        default:
            body = [middle[0], middle[1], middle[2], middle[3], middle[4], "0", "0", "0", "0", middle[5]]
        }
        return String([numberSystem] + body + [check])
    }
}

extension Character {
    fileprivate var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}
