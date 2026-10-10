import Foundation

/// What photo recognition adds to a draft for the confirmation sheet (PRD REC-2 to REC-5).
public struct DraftRecognition: Hashable, Sendable, Codable {
    /// A rectangle in a photo, each value 0 to 1 from the top left.
    public struct Box: Hashable, Sendable, Codable {
        /// The left edge.
        public var x: Double
        /// The top edge.
        public var y: Double
        /// The width.
        public var width: Double
        /// The height.
        public var height: Double

        /// Creates a box, clamped to the photo.
        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = min(max(x, 0), 1)
            self.y = min(max(y, 0), 1)
            self.width = min(max(width, 0), 1 - self.x)
            self.height = min(max(height, 0), 1 - self.y)
        }

        /// A square `size` wide centred on a point, moved inside the photo, for a food the
        /// user tapped that recognition missed.
        public static func around(x: Double, y: Double, size: Double = 0.25) -> Box {
            Box(
                x: min(max(x - size / 2, 0), 1 - size), y: min(max(y - size / 2, 0), 1 - size), width: size,
                height: size)
        }
    }

    /// How to use another angle's analysis (REC-5).
    public enum AngleUse: Hashable, Sendable {
        /// Use only the new analysis.
        case replace
        /// Keep both, taking each food's most confident identity and portion.
        case merge
    }

    /// What the opt-in Private Cloud Compute second look did with a low-confidence photo
    /// (ADR-009).
    public enum CloudCheck: Hashable, Sendable, Codable {
        /// It looked again and named these items too.
        case checked(Set<MealItem.ID>)
        /// Today's limit was reached, so the estimate is the device's alone.
        case limitReached
    }

    /// Where each recognised item is in the primary photo. Items recognition couldn't place
    /// have none.
    public var regions: [MealItem.ID: Box]
    /// Whether another angle could raise confidence, so the sheet offers one (REC-5).
    public var suggestsAnotherAngle: Bool
    /// The Private Cloud Compute second look; `nil` when there was none.
    public var cloudCheck: CloudCheck?

    /// Creates recognition details.
    public init(regions: [MealItem.ID: Box] = [:], suggestsAnotherAngle: Bool = false, cloudCheck: CloudCheck? = nil) {
        self.regions = regions
        self.suggestsAnotherAngle = suggestsAnotherAngle
        self.cloudCheck = cloudCheck
    }

    /// Whether Private Cloud Compute named `itemID` too.
    public func isCheckedInCloud(_ itemID: MealItem.ID) -> Bool {
        guard case .checked(let items) = cloudCheck else { return false }
        return items.contains(itemID)
    }

    fileprivate mutating func markCheckedInCloud(_ itemID: MealItem.ID) {
        guard case .checked(let items) = cloudCheck else {
            cloudCheck = .checked([itemID])
            return
        }
        cloudCheck = .checked(items.union([itemID]))
    }
}

extension MealDraft {
    /// The draft with only the items in `kept` (REC-4), renumbered, with confidence and the
    /// meal name recomputed.
    public func keeping(_ kept: Set<MealItem.ID>) -> MealDraft {
        var draft = self
        draft.meal.items = meal.items.filter { kept.contains($0.id) }
        draft.facts = facts.filter { kept.contains($0.key) }
        draft.recognition?.regions = (recognition?.regions ?? [:]).filter { kept.contains($0.key) }
        draft.refreshRecognisedMeal()
        return draft
    }

    /// The draft with a food the user pointed at in the photo, which recognition missed: an
    /// unnamed item for them to name, with a region around the point.
    public func addingMissedItem(at box: DraftRecognition.Box) -> (draft: MealDraft, itemID: MealItem.ID) {
        var draft = self
        let item = MealItem(position: meal.items.count, name: "")
        draft.meal.items.append(item)
        draft.recognition = draft.recognition ?? DraftRecognition()
        draft.recognition?.regions[item.id] = box
        return (draft, item.id)
    }

    /// The draft after analysing another angle (REC-5). Its photo is kept as an additional
    /// photo either way, and no further angle is offered.
    ///
    /// Merging matches foods by name: a food in both keeps its identity at the higher of the
    /// two confidences and takes the portion, values and facts of the more confident portion.
    public func addingAngle(_ angle: MealDraft, use: DraftRecognition.AngleUse) -> MealDraft {
        var draft = self
        draft.newPhotos += angle.newPhotos.map { photo in
            var photo = photo
            photo.role = .additional
            return photo
        }
        switch use {
        case .replace:
            draft.meal.items = angle.meal.items
            draft.facts = angle.facts
            draft.recognition?.regions = [:]
            draft.recognition?.cloudCheck = angle.recognition?.cloudCheck
        case .merge:
            for item in angle.meal.items {
                let checkedInCloud = angle.recognition?.isCheckedInCloud(item.id) == true
                guard let index = draft.meal.items.firstIndex(where: { $0.matchesName(of: item) }) else {
                    draft.meal.items.append(item)
                    draft.facts[item.id] = angle.facts[item.id]
                    if checkedInCloud { draft.recognition?.markCheckedInCloud(item.id) }
                    continue
                }
                let existing = draft.meal.items[index]
                if checkedInCloud { draft.recognition?.markCheckedInCloud(existing.id) }
                let identity = [existing.identityConfidence, item.identityConfidence].compactMap(\.self).max()
                guard (item.portionConfidence ?? Confidence(0)) > (existing.portionConfidence ?? Confidence(0)) else {
                    draft.meal.items[index].identityConfidence = identity
                    continue
                }
                draft.meal.items[index] = MealItem(
                    id: existing.id, name: existing.name, portion: item.portion, nutrition: item.nutrition,
                    estimatedNutrition: item.estimatedNutrition, identityConfidence: identity,
                    portionConfidence: item.portionConfidence, provenance: item.provenance, barcode: existing.barcode)
                draft.facts[existing.id] = angle.facts[item.id]
            }
        }
        draft.recognition?.suggestsAnotherAngle = false
        draft.refreshRecognisedMeal()
        return draft
    }

    /// Renumbers items and recomputes overall confidence and the generated meal name.
    private mutating func refreshRecognisedMeal() {
        for index in meal.items.indices {
            meal.items[index].position = index
        }
        meal.overallConfidence = Meal.overallConfidence(of: meal.items)
        meal.name = Meal.recognisedName(of: meal.items)
    }
}

extension Meal {
    /// Which half of an item's confidence is meant.
    public enum ConfidenceAspect: Hashable, Sendable {
        /// What the item is.
        case identity
        /// How much of it there is.
        case portion
    }

    /// The name of a meal made of `items`, such as "Roti, Dal and Rice"; `nil` when no
    /// item has a name yet.
    public static func recognisedName(of items: [MealItem]) -> String? {
        let names = items.map(\.name).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return names.isEmpty ? nil : names.formatted(.list(type: .and))
    }

    /// The item and aspect Bite is least sure about, for "I'm least sure about…" (REC-2);
    /// `nil` when every confidence is high or no item has any.
    public var leastCertain: (item: MealItem, aspect: ConfidenceAspect)? {
        let candidates = items.flatMap { item in
            [
                item.identityConfidence.map { (item, ConfidenceAspect.identity, $0) },
                item.portionConfidence.map { (item, ConfidenceAspect.portion, $0) },
            ]
            .compactMap(\.self)
        }
        guard let lowest = candidates.min(by: { $0.2 < $1.2 }), lowest.2.level != .high else { return nil }
        return (lowest.0, lowest.1)
    }
}

extension MealItem {
    fileprivate func matchesName(of other: MealItem) -> Bool {
        let name = name.trimmingCharacters(in: .whitespaces)
        return !name.isEmpty
            && name.caseInsensitiveCompare(other.name.trimmingCharacters(in: .whitespaces)) == .orderedSame
    }
}
