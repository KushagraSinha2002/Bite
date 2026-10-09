import Testing

@testable import BiteServices

struct SpeechLevelTests {
    @Test func mapsLoudnessOntoZeroToOne() {
        #expect(OnDeviceSpeechTranscriber.level(rms: 0) == 0)
        #expect(OnDeviceSpeechTranscriber.level(rms: 0.000_1) == 0)
        #expect(OnDeviceSpeechTranscriber.level(rms: 1) == 1)
        #expect(OnDeviceSpeechTranscriber.level(rms: 2) == 1)
        #expect(abs(OnDeviceSpeechTranscriber.level(rms: 0.1) - 0.6) < 0.001)
    }
}
