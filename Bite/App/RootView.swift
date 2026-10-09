import BiteDesignSystem
import SwiftUI

/// The app shell: Home and Diary tabs, each with its own navigation stack.
struct RootView: View {
    @State private var router = AppRouter()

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
        .environment(router)
    }
}

/// The screen for a pushed ``Route``.
struct RouteDestination: View {
    let route: Route

    var body: some View {
        switch route {
        case .meal:
            ContentUnavailableView {
                Label {
                    Text(.mealDetailPlaceholder)
                } icon: {
                    Image(.mascotCurious)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .accessibilityHidden(true)
                }
            }
            .background(.biteBackground)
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
