import Foundation
import SwiftData

/// Creates Bite's SwiftData container.
public enum BiteStore {
    /// Where the database lives.
    public enum Location: Sendable {
        /// A file on disk, for the running app.
        case onDisk(URL)
        /// Memory only, for previews, tests and UI tests.
        case inMemory
    }

    /// The app's database file: `Application Support/Bite/Bite.store`.
    ///
    /// Creates the folder if needed.
    public static func defaultURL() throws -> URL {
        let folder = URL.applicationSupportDirectory.appending(path: "Bite", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "Bite.store", directoryHint: .notDirectory)
    }

    /// Opens (or creates) the container at `location`, running any pending migrations.
    public static func makeContainer(_ location: Location) throws -> ModelContainer {
        let schema = Schema(versionedSchema: BiteSchemaV1.self)
        let configuration: ModelConfiguration
        switch location {
        case .onDisk(let url):
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        case .inMemory:
            configuration = ModelConfiguration(
                UUID().uuidString,
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
        }
        return try ModelContainer(for: schema, migrationPlan: BiteMigrationPlan.self, configurations: configuration)
    }
}
