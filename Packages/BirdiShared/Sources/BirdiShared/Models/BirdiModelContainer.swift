import Foundation
import SwiftData

public enum BirdiModelContainer {
    /// Builds the container for the versioned Birdi schema.
    ///
    /// `cloudKitDatabase` is `.none` on purpose: even if an iCloud entitlement is added before
    /// Phase 5 designs sync, SwiftData must not move alarm data off the device (T-01-12).
    public static func make(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: BirdiSchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        return try ModelContainer(
            for: schema,
            migrationPlan: BirdiMigrationPlan.self,
            configurations: configuration
        )
    }
}
