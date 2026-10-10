import BiteDesignSystem
import BiteDomain
import SwiftUI

/// The content of an ``AppSheet``. The app shell presents it, so any tab can open a sheet.
struct AppSheetView: View {
    let sheet: AppSheet

    @Environment(\.captureTransition) private var captureTransition
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch sheet {
        case .capture(let mode):
            CaptureView(initialMode: mode)
                .captureTransitionDestination(for: mode, in: captureTransition)
        case .confirm(let draft):
            NavigationStack {
                MealEditorHost(mode: .create, draft: draft) { dismiss() }
            }
        case .edit(let mealID):
            NavigationStack {
                EditMealSheet(mealID: mealID) { dismiss() }
            }
        case .settings:
            NavigationStack {
                SettingsView { dismiss() }
            }
        }
    }
}

/// Loads a saved meal for the editor. If it was deleted meanwhile, says so instead.
private struct EditMealSheet: View {
    enum LoadState: Equatable {
        case loading
        case loaded(Meal)
        case missing
    }

    let mealID: Meal.ID
    let onFinish: () -> Void

    @Environment(\.mealStore) private var mealStore
    @State private var state = LoadState.loading

    var body: some View {
        Group {
            switch state {
            case .loading:
                Rectangle().fill(.biteBackground).ignoresSafeArea()
            case .loaded(let meal):
                MealEditorHost(mode: .edit, draft: MealDraft(meal: meal), onFinish: onFinish)
            case .missing:
                ScrollView {
                    MascotMessage(expression: .uhOh, title: Text(.mealDeletedTitle), message: Text(.mealDeletedMessage))
                        .padding(.top, BiteSpacing.xxLarge)
                }
                .background(.biteBackground)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close, action: onFinish)
                    }
                }
            }
        }
        .task {
            guard state == .loading else { return }
            if let meal = try? await mealStore.meal(id: mealID) {
                state = .loaded(meal)
            } else {
                state = .missing
            }
        }
    }
}

extension EnvironmentValues {
    /// The namespace linking Home's capture buttons to the capture sheet's zoom transition.
    @Entry var captureTransition: Namespace.ID?
}

extension View {
    /// Marks a capture entry point as the source of the capture sheet's zoom transition.
    @ViewBuilder func captureTransitionSource(for mode: CaptureMode, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedTransitionSource(id: CaptureMode.transitionID(mode), in: namespace)
        } else {
            self
        }
    }

    /// Zooms the capture sheet out of the entry point that opened it.
    @ViewBuilder func captureTransitionDestination(for mode: CaptureMode, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            navigationTransition(.zoom(sourceID: CaptureMode.transitionID(mode), in: namespace))
        } else {
            self
        }
    }
}

extension CaptureMode {
    fileprivate static func transitionID(_ mode: CaptureMode) -> String {
        "capture-\(mode.rawValue)"
    }
}
