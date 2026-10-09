import Testing

@testable import BiteDomain

struct BarcodeTests {
    @Test func validEAN13IsKeptAsIs() throws {
        let barcode = try #require(Barcode("8901719101038"))
        #expect(barcode.gtin13 == "8901719101038")
        #expect(barcode.lookupCode == "8901719101038")
    }

    @Test func spacesAndHyphensAreIgnored() {
        #expect(Barcode("890 1719-101038")?.gtin13 == "8901719101038")
    }

    @Test(arguments: ["8901719101037", "1234", "abcdefghijklm", "", "123456789012345"])
    func invalidCodesAreRejected(code: String) {
        #expect(Barcode(code) == nil)
    }

    @Test func upcAIsPaddedToGTIN13() throws {
        let barcode = try #require(Barcode("036000291452", symbology: .upcA))
        #expect(barcode.gtin13 == "0036000291452")
        #expect(barcode.lookupCode == "0036000291452")
    }

    @Test func upcEExpandsToTheSameProductAsUPCA() throws {
        let upcE = try #require(Barcode("04252614", symbology: .upcE))
        let upcA = try #require(Barcode("042100005264", symbology: .upcA))
        #expect(upcE == upcA)
    }

    @Test func upcEWithWrongCheckDigitIsRejected() {
        #expect(Barcode("04252615", symbology: .upcE) == nil)
    }

    @Test func ean8KeepsItsShortLookupCode() throws {
        let barcode = try #require(Barcode("96385074", symbology: .ean8))
        #expect(barcode.gtin13 == "0000096385074")
        #expect(barcode.lookupCode == "96385074")
    }

    @Test func gtin14WithLeadingZeroIsAccepted() {
        #expect(Barcode("08901719101038")?.gtin13 == "8901719101038")
    }

    @Test(arguments: [
        ("04252614", "042100005264"),
        ("01234505", "012000003455"),
        ("01234531", "012300000451"),
        ("01234548", "012340000058"),
        ("01234567", "012345000067"),
    ])
    func upcEExpansionRules(upcE: String, upcA: String) {
        #expect(Barcode.expandUPCE(upcE) == upcA)
    }
}
