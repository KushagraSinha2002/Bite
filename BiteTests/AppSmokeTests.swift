import Foundation
import Testing

@testable import Bite

struct AppSmokeTests {
    @Test func appModuleLoads() {
        #expect(Bundle.main.bundleIdentifier != nil)
    }
}
