import BiteDesignSystem
import BiteDomain
import OSLog
import SwiftUI

extension View {
    /// Asks before deleting a meal, then deletes it from the store. There is no undo,
    /// because photos are deleted immediately (PRD STO-3). Used by Home, Diary and meal detail.
    /// - Parameters:
    ///   - meal: The meal awaiting confirmation; set it to show the dialog.
    ///   - onDeleted: Called after the meal is deleted.
    func confirmMealDeletion(_ meal: Binding<Meal?>, onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(MealDeletionModifier(pending: meal, onDeleted: onDeleted))
    }

    /// Edit and Delete for a meal in a list, as swipe actions and a context menu.
    /// - Parameter onDelete: Called when the user asks to delete; confirm with ``confirmMealDeletion(_:onDeleted:)``.
    func mealRowActions(for meal: Meal, onDelete: @escaping () -> Void) -> some View {
        modifier(MealRowActions(meal: meal, onDelete: onDelete))
    }
}

private struct MealDeletionModifier: ViewModifier {
    @Binding var pending: Meal?
    let onDeleted: () -> Void

    @Environment(\.mealStore) private var mealStore
    @State private var failed = false

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                Text(.deleteMealTitle),
                isPresented: Binding(
                    get: { pending != nil },
                    set: { if !$0 { pending = nil } }
                ),
                titleVisibility: .visible,
                presenting: pending
            ) { meal in
                Button(role: .destructive) {
                    Task { await delete(meal) }
                } label: {
                    Text(.commonDelete)
                }
                .accessibilityIdentifier("confirm-delete")
            } message: { meal in
                Text(meal.photos.isEmpty ? .deleteMealMessage : .deleteMealWithPhotoMessage)
            }
            .alert(Text(.deleteMealFailedTitle), isPresented: $failed) {
                Button(role: .cancel) {
                } label: {
                    Text(.commonOK)
                }
            } message: {
                Text(.deleteMealFailedMessage)
            }
    }

    private func delete(_ meal: Meal) async {
        do {
            try await mealStore.delete(mealID: meal.id)
            onDeleted()
        } catch {
            Log.ui.error("Deleting a meal failed: \(error)")
            failed = true
        }
    }
}

private struct MealRowActions: ViewModifier {
    let meal: Meal
    let onDelete: () -> Void

    @Environment(AppRouter.self) private var router

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .trailing) {
                deleteButton
                    .tint(.red)
                editButton
                    .tint(BiteColor.brandOrangeStrong)
            }
            .contextMenu {
                editButton
                deleteButton
            }
    }

    private var editButton: some View {
        Button {
            router.present(.edit(meal.id))
        } label: {
            Label {
                Text(.commonEdit)
            } icon: {
                Image(systemName: "pencil")
            }
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive, action: onDelete) {
            Label {
                Text(.commonDelete)
            } icon: {
                Image(systemName: "trash")
            }
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    MealDeletionPreview()
}

#Preview("Dark", traits: .seededDependencies) {
    MealDeletionPreview()
        .preferredColorScheme(.dark)
}

private struct MealDeletionPreview: View {
    @State private var meals = Meal.previewSamples(now: .now)
    @State private var pending: Meal?

    var body: some View {
        List(meals) { meal in
            MealRow(meal: meal)
                .mealRowActions(for: meal) { pending = meal }
        }
        .confirmMealDeletion($pending)
    }
}
