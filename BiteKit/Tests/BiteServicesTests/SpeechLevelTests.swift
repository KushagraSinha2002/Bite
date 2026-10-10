import Foundation
import Testing

@testable import BiteServices

struct SpeechLevelTests {
    private func decibels(_ samples: [Float], sampleRate: Double = 48_000) -> [Double] {
        samples.withUnsafeBufferPointer { OnDeviceSpeechTranscriber.decibels(in: $0, sampleRate: sampleRate) }
    }

    @Test func silenceIsTheFloor() {
        #expect(decibels(Array(repeating: 0, count: 2_400)) == [-80])
    }

    @Test func aFullScaleSineIsAboutMinusThree() throws {
        let sine = (0..<2_400).map { Float(sin(Double($0) * 2 * .pi * 440 / 48_000)) }
        let level = try #require(decibels(sine).first)
        #expect(abs(level + 3.01) < 0.1)
    }

    @Test func splitsBuffersIntoFiftyMillisecondWindows() {
        #expect(decibels(Array(repeating: 0.1, count: 4_800)).count == 2)
        #expect(decibels(Array(repeating: 0.1, count: 4_800 + 100)).count == 2)
        #expect(decibels(Array(repeating: 0.1, count: 4_800 + 1_200)).count == 3)
        #expect(abs(decibels([0.1, 0.1, 0.1, 0.1], sampleRate: 80)[0] + 20) < 0.001)
    }
}
