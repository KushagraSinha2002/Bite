import Foundation

/// Whether a meal is food or a particular kind of drink (PRD TAG-4).
///
/// Raw values are stored on disk; never rename a case without a schema migration.
public enum MealCategory: String, Sendable, Codable, CaseIterable {
    /// Any food.
    case food
    /// Plain water.
    case water
    /// Tea of any kind.
    case tea
    /// Coffee of any kind.
    case coffee
    /// Beer, wine, spirits, cocktails.
    case alcohol
    /// Any other drink (juice, soda, smoothie, milk).
    case otherDrink

    /// Whether this category is a drink.
    public var isBeverage: Bool {
        self != .food
    }
}

/// How a meal entered Bite (PRD CAP-1 to CAP-8).
///
/// Raw values are stored on disk; never rename a case without a schema migration.
public enum MealSource: String, Sendable, Codable, CaseIterable {
    /// Photo taken with the camera.
    case camera
    /// Photo picked from the library.
    case library
    /// Typed description.
    case text
    /// Spoken description, stored as transcribed text.
    case voice
    /// Packaged food barcode.
    case barcode
    /// Nutrition label scan.
    case label
    /// Repeat of a recent or saved meal.
    case repeatMeal = "repeat"
}

/// Where a nutrition value came from (PRD CON-7).
///
/// Raw values are stored on disk; never rename a case without a schema migration.
public enum Provenance: String, Sendable, Codable, CaseIterable {
    /// Read from a nutrition label.
    case label
    /// Looked up in a nutrition database.
    case database
    /// Estimated from a photo or description.
    case estimate
    /// Calories and macros guessed by a cloud model, not the food catalog.
    case modelEstimate
    /// Entered or edited by the user.
    case user
}

/// The purpose of a photo attached to a meal.
///
/// Raw values are stored on disk; never rename a case without a schema migration.
public enum PhotoRole: String, Sendable, Codable, CaseIterable {
    /// The photo that represents the meal.
    case primary
    /// An extra angle taken to improve confidence (PRD REC-5).
    case additional
}
