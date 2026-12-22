import CloudKit
import CloudSyncKit
import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import SQLiteData
import Testing

@testable import Galavant

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct SyncHealthModelTests {
  @Test @MainActor
  func reportCheckErrorIsDetailedAndClearsAfterSuccessfulCheck() async {
    let reports = SyncFailureReportSequence()
    let signals = SyncHealthSignals(
      isManuallyEnabled: { true },
      engine: { SyncEngineSignals(isRunning: true, isSendingChanges: false, isFetchingChanges: false) },
      accountStatus: { .available },
      pendingCount: { _ in 0 },
      failureReport: { _, _, _, _, verdictCache in
        try await reports.read(verdictCache: verdictCache)
      }
    )
    let model = withDependencies {
      $0.syncHealthSignals = signals
    } operation: {
      SyncHealthModel()
    }

    await withKnownIssue {
      await model.refresh()
    }

    let message = "Couldn’t check which records have synced: known report failure"
    #expect(model.displayStatus == .checkFailed(message))
    #expect(model.displayStatus.summary == "Couldn’t check sync")

    await model.refresh()

    #expect(model.displayStatus == .upToDate)
    #expect(await reports.readCount == 2)
  }
}

/// Sync status over a real engine's metadata: the live failure report, with the signals that
/// need an iCloud account or a running engine stubbed.
@Suite(.dependencies {
  try $0.bootstrapDatabase(syncMode: .configured(startImmediately: false))
})
struct SyncHealthRecordTests {
  @Dependency(\.defaultDatabase) private var database

  @Test @MainActor
  func oldPendingChangeNeedsAttentionUntilItUploads() async throws {
    let idea = try await insertIdea(named: "Tivoli Gardens", editedMinutesAgo: 31)
    let model = makeModel()

    await model.refresh()

    #expect(model.displayStatus.summary == "1 item hasn’t synced")
    #expect(model.notUploadedRows.map(\.title) == ["Tivoli Gardens"])

    try await database.write { db in
      try db.execute(
        sql: """
          UPDATE "sqlitedata_icloud"."sqlitedata_icloud_metadata"
          SET "lastKnownServerRecord" = ? WHERE "recordPrimaryKey" = ?
          """,
        arguments: [confirmedServerRecord(), idea.uuidString.lowercased()])
    }
    await model.refresh()

    #expect(model.displayStatus == .upToDate)
    #expect(model.notUploadedRows.isEmpty)
  }

  @Test @MainActor
  func youngPendingChangeIsStillUpToDate() async throws {
    _ = try await insertIdea(named: "Tivoli Gardens", editedMinutesAgo: 5)
    let model = makeModel()

    await model.refresh()

    #expect(model.displayStatus == .upToDate)
  }

  @Test @MainActor
  func notAppliedRecordNeedsAttention() async throws {
    try await database.write { db in
      try db.execute(sql: """
        INSERT INTO "sqlitedata_icloud"."sqlitedata_icloud_unsyncedRecordIDs"
          ("recordName", "zoneName", "ownerName") VALUES ('remote:ideas', 'zone', 'owner')
        """)
    }
    let model = makeModel()

    await model.refresh()

    #expect(model.displayStatus == .needsAttention(notUploaded: 0, notApplied: 1))
  }

  private func insertIdea(named name: String, editedMinutesAgo minutes: Double) async throws -> Idea.ID {
    let id = UUID()
    let editedAt = Date.now.addingTimeInterval(-minutes * 60)
    try await database.write { db in
      try Idea.insert { Idea.Draft(Idea(id: id, name: name)) }.execute(db)
      try db.execute(
        sql: """
          UPDATE "sqlitedata_icloud"."sqlitedata_icloud_metadata"
          SET "userModificationTime" = ? WHERE "recordPrimaryKey" = ?
          """,
        arguments: [Int64(editedAt.timeIntervalSince1970 * 1_000_000_000), id.uuidString.lowercased()])
      #expect(db.changesCount == 1)
    }
    return id
  }

  @MainActor
  private func makeModel() -> SyncHealthModel {
    var signals = SyncHealthSignals.liveValue
    signals.isManuallyEnabled = { true }
    signals.engine = { SyncEngineSignals(isRunning: true, isSendingChanges: false, isFetchingChanges: false) }
    signals.accountStatus = { .available }
    // A running engine holds its pending changes itself; the pending table fills only while it's stopped.
    signals.pendingCount = { _ in 0 }
    return withDependencies {
      $0.syncHealthSignals = signals
    } operation: {
      SyncHealthModel()
    }
  }
}

/// A server record whose change tag and date confirm every edit made before now.
private func confirmedServerRecord() -> Data {
  let archiver = NSKeyedArchiver(requiringSecureCoding: true)
  CKRecord(recordType: "ideas", recordID: CKRecord.ID(recordName: "confirmed"))
    .encodeSystemFields(with: archiver)
  archiver.encode("server-tag" as NSString, forKey: "ETag")
  archiver.encode(Date.now as NSDate, forKey: "RecordMtime")
  return archiver.encodedData
}

private actor SyncFailureReportSequence {
  private(set) var readCount = 0

  func read(verdictCache: SyncFailureVerdictCache) throws -> SyncHealthReport {
    readCount += 1
    guard readCount > 1 else { throw KnownReportFailure() }
    return SyncHealthReport(
      report: SyncFailureReport(notUploaded: [], notAppliedCount: 0),
      verdictCache: verdictCache
    )
  }
}

private struct KnownReportFailure: Error, CustomStringConvertible {
  var description: String { "known report failure" }
}
