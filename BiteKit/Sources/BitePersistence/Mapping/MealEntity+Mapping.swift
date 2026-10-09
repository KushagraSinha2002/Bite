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
        items = reconcile(
            existing: items ?? [], with: meal.items, id: \.id, in: context,
            make: { MealItemEntity(id: $0.id) },
            update: { entity, item in entity.apply(item) }
        )
        photos = reconcile(
            existing: photos ?? [], with: meal.photos, id: \.id, in: context,
            make: { MealPhotoEntity(id: $0.id) },
            update: { entity, photo in
                entity.fileName = photo.fileName
                entity.roleRaw = photo.role.rawValue
                entity.createdAt = photo.createdAt
            }
        )
    }
}

extension SavedMealEntity {
    /// The entity as a domain value.
    var domainValue: SavedMeal {
        SavedMeal(
            id: id,
            name: name,
            category: MealCategory(rawValue: categoryRaw) ?? .food,
            tags: tags,
            items: (items ?? []).map(\.domainValue).sorted { $0.position < $1.position },
            sourceMealID: sourceMealID,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// Copies `savedMeal` into the entity. The entity must already be inserted into `context`.
    func apply(_ savedMeal: SavedMeal, in context: ModelContext) {
        name = savedMeal.name
        categoryRaw = savedMeal.category.rawValue
        tags = savedMeal.tags
        sourceMealID = savedMeal.sourceMealID
        createdAt = savedMeal.createdAt
        updatedAt = savedMeal.updatedAt
        items = reconcile(
            existing: items ?? [], with: savedMeal.items, id: \.id, in: context,
            make: { SavedMealItemEntity(id: $0.id) },
            update: { entity, item in entity.apply(item) }
        )
    }
}

/// Inserts, updates and deletes child rows so they match `values`, matching by id.
///
/// Returns the rows in `values` order; assigning them to the parent's relationship sets the inverse.
private func reconcile<Entity: PersistentModel, Value>(
    existing: [Entity],
    with values: [Value],
    id: KeyPath<Value, UUID>,
    in context: ModelContext,
    make: (Value) -> Entity,
    update: (Entity, Value) -> Void
) -> [Entity] where Entity: IdentifiedEntity {
    let byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let keptIDs = Set(values.map { $0[keyPath: id] })
    for entity in existing where !keptIDs.contains(entity.id) {
        context.delete(entity)
    }
    return values.map { value in
        let entity: Entity
        if let match = byID[value[keyPath: id]] {
            entity = match
        } else {
            entity = make(value)
            context.insert(entity)
        }
        update(entity, value)
        return entity
    }
}

/// An entity with a stable UUID.
protocol IdentifiedEntity: AnyObject {
    var id: UUID { get }
}

extension MealItemEntity: IdentifiedEntity, ItemRecord {}
extension SavedMealItemEntity: IdentifiedEntity, ItemRecord {}
extension MealPhotoEntity: IdentifiedEntity {}

/// The columns meal items and saved-meal items share, so both map to ``MealItem`` the same way.
protocol ItemRecord: AnyObject {
    var id: UUID { get }
    var position: Int { get set }
    var name: String { get set }
    var portionAmount: Double? { get set }
    var portionUnitRaw: String { get set }
    var portionLabel: String { get set }
    var hasNutrition: Bool { get set }
    var calories: Double { get set }
    var protein: Double { get set }
    var carbohydrates: Double { get set }
    var fat: Double { get set }
    var estimatedCalories: Double? { get set }
    var estimatedProtein: Double? { get set }
    var estimatedCarbohydrates: Double? { get set }
    var estimatedFat: Double? { get set }
    var identityConfidence: Double? { get set }
    var portionConfidence: Double? { get set }
    var provenanceRaw: String { get set }
    var barcode: String? { get set }
}

extension ItemRecord {
    /// The row as a domain value. Unknown raw values fall back to safe defaults.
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
            nutrition: hasNutrition
                ? Nutrition(calories: calories, protein: protein, carbohydrates: carbohydrates, fat: fat) : nil,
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
            provenance: Provenance(rawValue: provenanceRaw) ?? .user,
            barcode: barcode.flatMap { Barcode($0) }
        )
    }

    /// Copies `item` into the row.
    func apply(_ item: MealItem) {
        position = item.position
        name = item.name
        portionAmount = item.portion.amount
        portionUnitRaw = item.portion.unit.rawValue
        portionLabel = item.portion.label
        hasNutrition = item.nutrition != nil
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
        barcode = item.barcode?.gtin13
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
