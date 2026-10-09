import BiteDomain

/// Accepts a barcode only when two consecutive camera frames read the same valid code.
///
/// A single frame can misread a digit; the check digit catches most misreads and the
/// second matching frame catches the rest.
nonisolated struct BarcodeConfirmer {
    private var candidate: Barcode?
    private var confirmed: Barcode?

    /// Feeds one frame's reading. Returns the barcode the first time it is confirmed.
    mutating func read(_ rawValue: String?, symbology: Barcode.Symbology) -> Barcode? {
        guard let rawValue, let barcode = Barcode(rawValue, symbology: symbology) else {
            candidate = nil
            return nil
        }
        defer { candidate = barcode }
        guard candidate == barcode, confirmed != barcode else { return nil }
        confirmed = barcode
        return barcode
    }

    /// Forgets earlier readings, so the same code can be confirmed again.
    mutating func reset() {
        candidate = nil
        confirmed = nil
    }
}
