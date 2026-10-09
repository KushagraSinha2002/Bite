import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Makes the editor's model from the environment's stores, once, and shows the editor.
struct MealEditorHost: View {
    let mode: MealEditorModel.Mode
    let draft: MealDraft
    let onFinish: () -> Void

    @Environment(\.mealStore) private var mealStore
    @Environment(\.photoStore) private var photoStore
    @Environment(\.savedMealStore) private var savedMealStore
    @Environment(\.draftStore) private var draftStore
    @State private var model: MealEditorModel?

    var body: some View {
        Group {
            if let model {
                MealEditorView(model: model, onFinish: onFinish)
            } else {
                Rectangle().fill(.biteBackground).ignoresSafeArea()
            }
        }
        .onAppear {
            guard model == nil else { return }
            model = MealEditorModel(
                mode: mode, draft: draft, mealStore: mealStore, photoStore: photoStore,
                savedMealStore: savedMealStore, draftStore: draftStore)
        }
    }
}

#if DEBUG
    #Preview("Confirm", traits: .seededDependencies) {
        NavigationStack {
            MealEditorHost(mode: .create, draft: .previewPackaged) {}
        }
    }

    #Preview("Confirm, AX5", traits: .seededDependencies) {
        NavigationStack {
            MealEditorHost(mode: .create, draft: .previewPackaged) {}
        }
        .dynamicTypeSize(.accessibility5)
    }

    #Preview("Edit, dark", traits: .seededDependencies) {
        NavigationStack {
            MealEditorHost(mode: .edit, draft: MealDraft(meal: Meal.previewSamples(now: .now)[0])) {}
        }
        .preferredColorScheme(.dark)
    }

    extension MealDraft {
        /// A biscuit pack from the database plus a homemade item without values.
        static var previewPackaged: MealDraft {
            let facts = NutritionFacts(
                per100: Nutrition(calories: 454, protein: 6.9, carbohydrates: 77, fat: 13),
                perServing: Nutrition(calories: 85, protein: 1.3, carbohydrates: 14.4, fat: 2.4),
                servingAmount: 18.8,
                servingLabel: "4 biscuits (18.8 g)"
            )
            let (portion, nutrition) = facts.defaultPortion()
            let biscuits = MealItem(
                name: "Parle-G Glucose Biscuits", portion: portion, nutrition: nutrition,
                estimatedNutrition: nutrition, provenance: .database)
            let chai = MealItem(position: 1, name: "Chai", portion: Portion(amount: 1, unit: .serving, label: "1 cup"))
            return MealDraft(
                meal: Meal(name: "Chai and biscuits", source: .barcode, items: [biscuits, chai]),
                facts: [biscuits.id: facts])
        }
    }
#endif
