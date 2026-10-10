import BiteDomain
import Observation

/// The tabs of the app shell.
enum AppTab: Hashable {
    case home
    case diary
}

/// A screen pushed onto a tab's navigation stack. Routes carry IDs, never models.
enum Route: Hashable {
    case meal(Meal.ID)
}

/// A modal sheet.
enum AppSheet: Hashable, Identifiable {
    /// The capture sheet, opening in the given mode.
    case capture(CaptureMode)
    /// The editor confirming a meal that needs no capture: a repeat or a recovered draft.
    case confirm(MealDraft)
    /// The editor changing a saved meal.
    case edit(Meal.ID)
    /// Settings.
    case settings

    var id: String {
        switch self {
        case .capture: "capture"
        case .confirm(let draft): "confirm-\(draft.meal.id)"
        case .edit(let mealID): "edit-\(mealID)"
        case .settings: "settings"
        }
    }
}

/// Navigation state for the whole app: selected tab, one path per tab, presented sheet.
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var homePath: [Route] = []
    var diaryPath: [Route] = []
    var sheet: AppSheet?
    /// Counts meals logged this session, so Home can celebrate each one.
    private(set) var loggedMeals = 0

    /// Selects `tab` and pushes `route` onto its stack.
    func show(_ route: Route, in tab: AppTab) {
        selectedTab = tab
        switch tab {
        case .home: homePath.append(route)
        case .diary: diaryPath.append(route)
        }
    }

    /// Pops `tab` back to its root screen.
    func popToRoot(_ tab: AppTab) {
        switch tab {
        case .home: homePath.removeAll()
        case .diary: diaryPath.removeAll()
        }
    }

    /// Presents `sheet`, replacing any sheet already shown.
    func present(_ sheet: AppSheet) {
        if case .capture = sheet {
            FlowSignpost.begin(.captureOpen)
        }
        self.sheet = sheet
    }

    /// Dismisses the presented sheet, if any.
    func dismissSheet() {
        sheet = nil
    }

    /// Records that a new meal was saved.
    func mealLogged() {
        loggedMeals += 1
    }
}
