import OSLog
import SwiftUI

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
