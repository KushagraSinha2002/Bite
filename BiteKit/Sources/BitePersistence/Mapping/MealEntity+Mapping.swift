import BiteDomain
import Foundation
import SwiftData

extension MealEntity {
    /// The entity as a domain value. Unknown raw values fall back to safe defaults.
    var domainValue: Meal {
        Meal(
            id: id,
            loggedAt: loggedAt,
            name: name,
            category: MealCategory(rawValue: categoryRaw) ?? .food,
            tags: tags,
            notes: notes,
            source: MealSource(rawValue: sourceRaw) ?? .text,
            items: (items ?? []).map(\.domainValue).sorted { $0.position < $1.position },
            photos: (photos ?? []).map { $0.domainValue(mealID: id) }.sorted { $0.createdAt < $1.createdAt },
            overallConfidence: overallConfidence.map(Confidence.init),
            healthSyncEnabled: healthSyncEnabled,
            revision: revision,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// Copies `meal` into the entity, inserting, updating and deleting child rows by id.
    ///
    /// The entity must already be inserted into `context`.
    func apply(_ meal: Meal, in context: ModelContext) {
        loggedAt = meal.loggedAt
        name = meal.name
        categoryRaw = meal.category.rawValue
        tags = meal.tags
        notes = meal.notes
        sourceRaw = meal.source.rawValue
        overallConfidence = meal.overallConfidence?.value
        healthSyncEnabled = meal.healthSyncEnabled
        revision = meal.revision
        createdAt = meal.createdAt
        updatedAt = meal.updatedAt
        reconcileItems(meal.items, in: context)
        reconcilePhotos(meal.photos, in: context)
    }

    private func reconcileItems(_ newItems: [MealItem], in context: ModelContext) {
        let existing = Dictionary((items ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let keptIDs = Set(newItems.map(\.id))
        for entity in existing.values where !keptIDs.contains(entity.id) {
            context.delete(entity)
        }
        for item in newItems {
            let entity: MealItemEntity
            if let match = existing[item.id] {
                entity = match
            } else {
                entity = MealItemEntity(id: item.id)
                context.insert(entity)
                entity.meal = self
            }
            entity.apply(item)
        }
    }

    private func reconcilePhotos(_ newPhotos: [MealPhoto], in context: ModelContext) {
        let existing = Dictionary((photos ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let keptIDs = Set(newPhotos.map(\.id))
        for entity in existing.values where !keptIDs.contains(entity.id) {
            context.delete(entity)
        }
        for photo in newPhotos {
            let entity: MealPhotoEntity
            if let match = existing[photo.id] {
                entity = match
            } else {
                entity = MealPhotoEntity(id: photo.id)
                context.insert(entity)
                entity.meal = self
            }
            entity.fileName = photo.fileName
            entity.roleRaw = photo.role.rawValue
            entity.createdAt = photo.createdAt
        }
    }
}

extension MealItemEntity {
    var domainValue: MealItem {
        MealItem(
            id: id,
            position: position,
            name: name,
            portion: Portion(
                amount: portionAmount,
                unit: Portion.Unit(rawValue: portionUnitRaw) ?? .serving,
                label: portionLabel
            ),
            nutrition: Nutrition(calories: calories, protein: protein, carbohydrates: carbohydrates, fat: fat),
            estimatedNutrition: estimatedCalories.map {
                Nutrition(
                    calories: $0,
                    protein: estimatedProtein ?? 0,
                    carbohydrates: estimatedCarbohydrates ?? 0,
                    fat: estimatedFat ?? 0
                )
            },
            identityConfidence: identityConfidence.map(Confidence.init),
            portionConfidence: portionConfidence.map(Confidence.init),
            provenance: Provenance(rawValue: provenanceRaw) ?? .user
        )
    }

    func apply(_ item: MealItem) {
        position = item.position
        name = item.name
        portionAmount = item.portion.amount
        portionUnitRaw = item.portion.unit.rawValue
        portionLabel = item.portion.label
        calories = item.nutrition?.calories ?? 0
        protein = item.nutrition?.protein ?? 0
        carbohydrates = item.nutrition?.carbohydrates ?? 0
        fat = item.nutrition?.fat ?? 0
        estimatedCalories = item.estimatedNutrition?.calories
        estimatedProtein = item.estimatedNutrition?.protein
        estimatedCarbohydrates = item.estimatedNutrition?.carbohydrates
        estimatedFat = item.estimatedNutrition?.fat
        identityConfidence = item.identityConfidence?.value
        portionConfidence = item.portionConfidence?.value
        provenanceRaw = item.provenance.rawValue
    }
}

extension MealPhotoEntity {
    func domainValue(mealID: Meal.ID) -> MealPhoto {
        MealPhoto(
            id: id,
            mealID: mealID,
            fileName: fileName,
            role: PhotoRole(rawValue: roleRaw) ?? .primary,
            createdAt: createdAt
        )
    }
}
