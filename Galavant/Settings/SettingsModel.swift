import CloudKit
import Dependencies
import GalavantSchema
import Observation
import SQLiteData
import os

/// Owns Settings state for travel-party sharing and the shared taste summary.
/// The sync work lives in SQLiteData's `SyncEngine`; this model ensures the
/// default travel party exists and hands its `SharedRecord` to CloudSharingView.
@MainActor
@Observable
final class SettingsModel {
  /// The in-flight CloudKit share, presented as the system sharing sheet.
  var sharedRecord: SharedRecord?
  var travelPartyID: TravelParty.ID?
  var sharedTasteSummary = "Not set"
  var sharingAccess: TravelPartySharingAccess = .checking

  @ObservationIgnored @Dependency(\.defaultDatabase) private var database
  @ObservationIgnored @Dependency(\.defaultSyncEngine) private var syncEngine
  @ObservationIgnored @Dependency(\.syncEngineAvailable) private var syncEngineAvailable
  func refreshTravelProfile() async {
    do {
      let party = try await database.write { db in
        try TravelParty.ensureDefault(in: db)
      }
      travelPartyID = party.id
      let shared = try await database.read { db in
        let profiles = try TravelProfile.where { $0.travelPartyID.eq(party.id) }.fetchAll(db)
        let metadata = try? SyncMetadata.find(party.syncMetadataID).fetchOne(db)
        let access = TravelPartySharingAccess.resolve(
          ownerName: metadata?.ownerName,
          sharedBy: metadata?.share?.owner.userIdentity.nameComponents)
        let preferences = TravelProfile.survivingProfiles(travelPartyID: party.id, profiles: profiles)
          .first { $0.plannerID == nil }?.preferences ?? ""
        return (preferences, access)
      }
      sharingAccess = shared.1
      let firstLine = shared.0
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .components(separatedBy: .newlines)
        .first ?? ""
      sharedTasteSummary = firstLine.isEmpty ? "Not set" : firstLine
    } catch {
      travelPartyID = nil
      sharingAccess = .unavailable
      sharedTasteSummary = "Not set"
    }
  }

  func shareTravelPartyButtonTapped() async {
    guard sharingAccess == .owner else { return }
    guard syncEngineAvailable else {
      reportIssue("Sync engine unavailable; sharing requires another launch")
      return
    }
    await withErrorReporting {
      let travelParty = try await database.write { db in
        try TravelParty.ensureDefault(in: db)
      }
      sharedRecord = try await syncEngine.share(record: travelParty) {
        $0[CKShare.SystemFieldKey.title] = "Galavant Travel Party"
      }
      #if DEBUG
        if let url = sharedRecord?.share.url {
          Logger(subsystem: "com.jonphillips.galavant", category: "Sharing")
            .warning("TRAVEL PARTY SHARE URL: \(url.absoluteString, privacy: .public)")
        }
      #endif
    }
  }
}

enum TravelPartySharingAccess: Equatable {
  case checking
  case unavailable
  case owner
  case participant(String?)

  static func resolve(ownerName: String?, sharedBy: PersonNameComponents?) -> Self {
    guard let ownerName, ownerName != CKCurrentUserDefaultName else { return .owner }
    let name = sharedBy.map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) }
      .flatMap { $0.isEmpty ? nil : $0 }
    return .participant(name)
  }

  var description: String {
    switch self {
    case .checking: "Checking sharing…"
    case .unavailable: "Sharing unavailable"
    case .owner: "Share Travel Party"
    case let .participant(name?): "Shared by \(name)"
    case .participant(nil): "Shared with you"
    }
  }
}
