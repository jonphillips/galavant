import CloudKit
import CloudSyncKit
import Dependencies
import DependenciesMacros
import GalavantSchema
import SQLiteData

struct SyncEngineSignals: Sendable {
  var isRunning: Bool
  var isSendingChanges: Bool
  var isFetchingChanges: Bool
}

struct SyncHealthReport: Sendable {
  var report: SyncFailureReport
  var verdictCache: SyncFailureVerdictCache
}

@DependencyClient
struct SyncHealthSignals: Sendable {
  var isManuallyEnabled: @Sendable () -> Bool = { false }
  var engine: @Sendable () -> SyncEngineSignals = {
    SyncEngineSignals(isRunning: false, isSendingChanges: false, isFetchingChanges: false)
  }
  var accountStatus: @Sendable () async -> SyncAccountStatus = { .couldNotDetermine }
  var pendingCount: @Sendable (_ database: any DatabaseWriter) async -> Int = { _ in 0 }
  var failureReport: @Sendable (
    _ database: any DatabaseWriter,
    _ isEngineRunning: Bool,
    _ isSendingChanges: Bool,
    _ isFetchingChanges: Bool,
    _ verdictCache: SyncFailureVerdictCache
  ) async throws -> SyncHealthReport
}

extension SyncHealthSignals: TestDependencyKey {
  static let testValue = Self()
}

extension SyncHealthSignals: DependencyKey {
  static let liveValue = Self(
    isManuallyEnabled: { GalavantCloudSync.isManuallyEnabled() },
    engine: {
      @Dependency(\.defaultSyncEngine) var syncEngine
      @Dependency(\.syncEngineAvailable) var syncEngineAvailable
      let isRunning = syncEngineAvailable && syncEngine.isRunning
      return SyncEngineSignals(
        isRunning: isRunning,
        isSendingChanges: isRunning && syncEngine.isSendingChanges,
        isFetchingChanges: isRunning && syncEngine.isFetchingChanges
      )
    },
    accountStatus: {
      do {
        let status = try await CKContainer(identifier: GalavantCloudSync.containerIdentifier)
          .accountStatus()
        return SyncAccountStatus(status)
      } catch {
        return .couldNotDetermine
      }
    },
    pendingCount: { database in
      (try? await GalavantCloudSync.pendingRecordZoneChangeCount(in: database)) ?? 0
    },
    failureReport: { database, isEngineRunning, isSendingChanges, isFetchingChanges, verdictCache in
      let result = try await GalavantCloudSync.syncFailureReport(
        in: database,
        isEngineRunning: isEngineRunning,
        isSendingChanges: isSendingChanges,
        isFetchingChanges: isFetchingChanges,
        verdictCache: verdictCache
      )
      return SyncHealthReport(report: result.report, verdictCache: result.verdictCache)
    }
  )
}

extension DependencyValues {
  var syncHealthSignals: SyncHealthSignals {
    get { self[SyncHealthSignals.self] }
    set { self[SyncHealthSignals.self] = newValue }
  }
}
