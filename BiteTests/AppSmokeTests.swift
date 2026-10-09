import BiteDomain
import Foundation
import Testing

@testable import Bite

struct AppSmokeTests {
    @Test func appModuleLoads() {
        #expect(Bundle.main.bundleIdentifier != nil)
    }

    @Test func uiTestingArgumentSelectsInMemoryLaunch() {
        guard case .ready = AppLaunch.start(arguments: [LaunchArgument.uiTesting], environment: [:]) else {
            Issue.record("UI-testing launch did not produce dependencies")
            return
        }
    }

    @Test func launchArgumentDetection() {
        #expect(LaunchArgument.isPresent("-ui-testing", in: ["Bite", "-ui-testing"]))
        #expect(!LaunchArgument.isPresent("-ui-testing", in: ["Bite"]))
    }

    @Test func analysisFailureArgumentNamesAnError() {
        #expect(UITestingServices.analysisFailure(in: ["Bite", "-analysis-failure", "offline"]) == .offline)
        #expect(UITestingServices.analysisFailure(in: ["Bite", "-analysis-failure", "nonsense"]) == nil)
        #expect(UITestingServices.analysisFailure(in: ["Bite"]) == nil)
    }
}
