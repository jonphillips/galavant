import Dependencies
import GalavantSchema
import Observation
import os
import SQLiteData

@MainActor
@Observable
final class EnrichmentCleanupModel {
  @ObservationIgnored @Dependency(\.defaultDatabase) private var database
  private let logger = Logger(subsystem: "com.jonphillips.galavant", category: "EnrichmentCleanup")

  func run() async {
    await withErrorReporting {
      let counts = try await database.write { db in try EnrichmentCleanup.run(in: db) }
      if counts.photos > 0 || counts.evaluations > 0 {
        logger.info("Removed \(counts.photos) duplicate photos and \(counts.evaluations) duplicate evaluations")
      }
    }
  }
}
