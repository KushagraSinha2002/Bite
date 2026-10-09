import BiteDomain
import Testing

struct ConfidenceTests {
    @Test(arguments: [
        (-0.5, 0.0),
        (0.0, 0.0),
        (0.42, 0.42),
        (1.0, 1.0),
        (7.0, 1.0),
        (Double.nan, 0.0),
    ])
    func valueIsClampedToUnitRange(input: Double, expected: Double) {
        #expect(Confidence(input).value == expected)
    }

    @Test(arguments: [
        (0.0, Confidence.Level.low),
        (0.49, .low),
        (0.5, .medium),
        (0.79, .medium),
        (0.8, .high),
        (1.0, .high),
    ])
    func levelBuckets(value: Double, level: Confidence.Level) {
        #expect(Confidence(value).level == level)
    }

    @Test func ordersByValue() {
        #expect(Confidence(0.2) < Confidence(0.9))
    }
}
