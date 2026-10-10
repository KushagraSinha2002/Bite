import OSLog
import SwiftUI
import UIKit

@main
struct BiteApp: App {
    @State private var launch = AppLaunch.start()

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let dependencies):
                RootView()
                    .dependencies(dependencies)
                    .task { await dependencies.startupMaintenance() }
            case .failed:
                StoreFailureView { launch = AppLaunch.start() }
            }
        }
    }
}

/// The result of building the composition root at launch.
enum AppLaunch {
    case ready(AppDependencies)
    case failed

    static func start(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> AppLaunch {
        do {
            if LaunchArgument.isPresent(LaunchArgument.uiTesting, in: arguments) {
                // XCUITest waits up to 60 s per step for an animations-finished signal that a
                // stalled simulator never sends, which overruns the test time allowance.
                UIView.setAnimationsEnabled(false)
                let seed = LaunchArgument.isPresent(LaunchArgument.seedSampleMeals, in: arguments)
                return .ready(try .uiTesting(seedSampleMeals: seed))
            }
            if environment["XCTestConfigurationFilePath"] != nil {
                return .ready(try .inMemory())
            }
            return .ready(try .live())
        } catch {
            Log.app.error("Could not open the store: \(error)")
            return .failed
        }
    }
}
