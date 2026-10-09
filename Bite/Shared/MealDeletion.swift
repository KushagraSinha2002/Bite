import BiteDomain
import SwiftUI

extension View {
    /// Asks before deleting a meal. There is no undo, because photos are deleted
    /// immediately (PRD STO-3). Used by Home, Diary and meal detail.
    /// - Parameters:
    ///   - meal: The meal awaiting confirmation; set it to show the dialog.
    ///   - onDelete: Called with the meal when the user confirms.
    func confirmMealDeletion(_ meal: Binding<Meal?>, onDelete: @escaping (Meal) -> Void) -> some View {
        confirmationDialog(
            Text(.deleteMealTitle),
            isPresented: Binding(
                get: { meal.wrappedValue != nil },
                set: { if !$0 { meal.wrappedValue = nil } }
            ),
            titleVisibility: .visible,
            presenting: meal.wrappedValue
        ) { pending in
            Button(role: .destructive) {
                onDelete(pending)
            } label: {
                Text(.commonDelete)
            }
        } message: { pending in
            Text(pending.photos.isEmpty ? .deleteMealMessage : .deleteMealWithPhotoMessage)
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
                .swipeActions {
                    Button(role: .destructive) {
                        pending = meal
                    } label: {
                        Label {
                            Text(.commonDelete)
                        } icon: {
                            Image(systemName: "trash")
                        }
                    }
                }
        }
        .confirmMealDeletion($pending) { meal in
            meals.removeAll { $0.id == meal.id }
        }
    }
}
