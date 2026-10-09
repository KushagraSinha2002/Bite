import BiteDesignSystem
import SwiftUI

/// The app shell: Home and Diary tabs, each with its own navigation stack, and the one
/// sheet presenter, so any screen can open capture or the editor.
struct RootView: View {
    @State private var router = AppRouter()
    @State private var dayClock = DayClock()
    @Namespace private var captureTransition

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab(value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView()
                        .navigationDestination(for: Route.self, destination: RouteDestination.init)
                }
            } label: {
                Label {
                    Text(.tabHome)
                } icon: {
                    Image(systemName: "house")
                }
            }

            Tab(value: AppTab.diary) {
                NavigationStack(path: $router.diaryPath) {
                    DiaryView()
                        .navigationDestination(for: Route.self, destination: RouteDestination.init)
                }
            } label: {
                Label {
                    Text(.tabDiary)
                } icon: {
                    Image(systemName: "book.pages")
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(BiteColor.brandOrangeStrong)
        .sheet(item: $router.sheet) { sheet in
            AppSheetView(sheet: sheet)
        }
        .environment(\.captureTransition, captureTransition)
        .environment(router)
        .environment(dayClock)
        .task { await dayClock.run() }
    }
}

/// The screen for a pushed ``Route``.
struct RouteDestination: View {
    let route: Route

    var body: some View {
        switch route {
        case .meal(let mealID):
            MealDetailView(mealID: mealID)
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    RootView()
}

#Preview("Dark", traits: .seededDependencies) {
    RootView()
        .preferredColorScheme(.dark)
}
