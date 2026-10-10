import BiteDomain
import Foundation
import Testing

struct DraftRecognitionTests {
    private func item(
        _ name: String, calories: Double = 100, identity: Double = 0.9, portion: Double = 0.9, servings: Double = 1
    ) -> MealItem {
        MealItem(
            name: name, portion: .servings(servings, each: "1 bowl"), nutrition: Nutrition(calories: calories),
            estimatedNutrition: Nutrition(calories: calories), identityConfidence: Confidence(identity),
            portionConfidence: Confidence(portion), provenance: .estimate)
    }

    private func draft(_ items: [MealItem]) -> MealDraft {
        let regions = Dictionary(
            uniqueKeysWithValues: items.map { ($0.id, DraftRecognition.Box.around(x: 0.5, y: 0.5)) })
        var meal = Meal(name: Meal.recognisedName(of: items), source: .camera, items: items)
        meal.overallConfidence = Meal.overallConfidence(of: items)
        return MealDraft(
            meal: meal, newPhotos: [DraftPhoto(data: Data([1]))],
            recognition: DraftRecognition(regions: regions, suggestsAnotherAngle: true))
    }

    @Test func boxesStayInsideThePhoto() {
        let corner = DraftRecognition.Box.around(x: 0.98, y: 0.01)
        #expect(corner == DraftRecognition.Box(x: 0.75, y: 0, width: 0.25, height: 0.25))
        #expect(DraftRecognition.Box(x: 0.9, y: -1, width: 0.5, height: 2).width.isApproximately(0.1))
    }

    @Test func keepingDropsUnselectedItemsAndRenames() {
        let roti = item("Roti")
        let cake = item("Cake", identity: 0.3)
        let draft = draft([roti, cake, item("Dal")])

        let kept = draft.keeping([roti.id, draft.meal.items[2].id])

        #expect(kept.meal.items.map(\.name) == ["Roti", "Dal"])
        #expect(kept.meal.items.map(\.position) == [0, 1])
        #expect(kept.meal.name == "Roti and Dal")
        #expect(kept.recognition?.regions[cake.id] == nil)
        #expect(kept.meal.overallConfidence?.value == 0.9)
    }

    @Test func missedItemIsUnnamedWithARegion() {
        let (added, itemID) = draft([item("Rice")]).addingMissedItem(at: .around(x: 0.2, y: 0.2))
        #expect(added.meal.items.last?.id == itemID)
        #expect(added.meal.items.last?.name == "")
        #expect(added.recognition?.regions[itemID] != nil)
    }

    @Test func leastCertainIsTheLowestConfidenceUnlessAllHigh() {
        let rice = item("Rice", identity: 0.9, portion: 0.35)
        let meal = draft([item("Dal", identity: 0.6), rice]).meal
        #expect(meal.leastCertain?.item.id == rice.id)
        #expect(meal.leastCertain?.aspect == .portion)
        #expect(draft([item("Dal")]).meal.leastCertain == nil)
    }

    @Test func mergingAngleTakesTheMoreConfidentEvidence() {
        let dal = item("Dal", identity: 0.6, portion: 0.35, servings: 1)
        let rice = item("Rice", identity: 0.9, portion: 0.9)
        let base = draft([dal, rice])
        let angle = draft([
            item("dal", calories: 150, identity: 0.8, portion: 0.85, servings: 1.5),
            item("Rice", identity: 0.5, portion: 0.3, servings: 3), item("Papad"),
        ])

        let merged = base.addingAngle(angle, use: .merge)

        #expect(merged.meal.items.map(\.name) == ["Dal", "Rice", "Papad"])
        #expect(merged.meal.items[0].id == dal.id)
        #expect(merged.meal.items[0].portion.amount == 1.5)
        #expect(merged.meal.items[0].identityConfidence?.value == 0.8)
        #expect(merged.meal.items[1].portion.amount == 1)
        #expect(merged.meal.items[1].identityConfidence?.value == 0.9)
        #expect(merged.recognition?.regions[dal.id] != nil)
        #expect(merged.recognition?.suggestsAnotherAngle == false)
        #expect(merged.newPhotos.map(\.role) == [.primary, .additional])
    }

    @Test func replacingAngleUsesOnlyTheNewItems() {
        let base = draft([item("Dal")])
        let replaced = base.addingAngle(draft([item("Sambar")]), use: .replace)

        #expect(replaced.meal.items.map(\.name) == ["Sambar"])
        #expect(replaced.meal.name == "Sambar")
        #expect(replaced.recognition?.regions.isEmpty == true)
        #expect(replaced.newPhotos.count == 2)
    }

    @Test func angleKeepsWhatPrivateCloudComputeChecked() {
        let dal = item("Dal", identity: 0.4)
        var base = draft([dal, item("Rice")])
        base.recognition?.cloudCheck = .limitReached
        var angle = draft([item("Dal"), item("Papad")])
        angle.recognition?.cloudCheck = .checked(Set(angle.meal.items.map(\.id)))

        let merged = base.addingAngle(angle, use: .merge)
        #expect(merged.meal.items.map { merged.recognition?.isCheckedInCloud($0.id) == true } == [true, false, true])

        let replaced = base.addingAngle(draft([item("Sambar")]), use: .replace)
        #expect(replaced.recognition?.cloudCheck == nil)
    }
}

extension Double {
    fileprivate func isApproximately(_ other: Double) -> Bool {
        abs(self - other) < 1e-9
    }
}
