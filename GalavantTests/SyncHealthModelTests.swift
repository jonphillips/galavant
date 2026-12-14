import CloudSyncKit
import Dependencies
import DependenciesTestSupport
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
