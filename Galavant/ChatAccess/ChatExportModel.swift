import ChatAccessKit
import Dependencies
import Foundation
import GalavantSchema
import Observation
import SQLiteData
import UIKit

private struct ChatExportRows: Sendable {
  var trips: [Trip]
  var entries: [TripIdea]
  var ideas: [Idea]
  var stays: [TripStay]
  var dayRegions: [TripDayRegion]
  var regions: [MapRegion]
  var constraints: [CalendarTripConstraint]
  var alternativeGroups: [TripAlternativeGroup]
  var profiles: [TravelProfile]
  var tasteNotes: [TasteNote]
  var planners: [Planner]

  static func fetch(in db: Database) throws -> Self {
    Self(
      trips: try Trip.all.fetchAll(db), entries: try TripIdea.all.fetchAll(db), ideas: try Idea.all.fetchAll(db),
      stays: try TripStay.all.fetchAll(db), dayRegions: try TripDayRegion.all.fetchAll(db), regions: try MapRegion.all.fetchAll(db),
      constraints: try CalendarTripConstraint.all.fetchAll(db), alternativeGroups: try TripAlternativeGroup.all.fetchAll(db),
      profiles: try TravelProfile.all.fetchAll(db), tasteNotes: try TasteNote.all.fetchAll(db),
      planners: try Planner.all.fetchAll(db)
    )
  }
}

private struct ChatExportSettings: @unchecked Sendable {
  var defaults: UserDefaults
  var enabledKey: String

  var isEnabled: Bool { defaults.bool(forKey: enabledKey) }
}

@MainActor
@Observable
final class ChatExportModel: NSObject {
  @ObservationIgnored private let refreshModel: ChatAccessExportRefresh

  init(defaults: UserDefaults = .standard) {
    @Dependency(\.defaultDatabase) var database
    @Dependency(\.date) var date
    @Dependency(\.uuid) var uuid
    @Dependency(\.chatAccessContainer) var folderClient
    let writer = ChatAccessExportWriter(defaults: defaults, makeUUID: { uuid() })
    let settings = ChatExportSettings(defaults: defaults, enabledKey: ChatInboxModel.enabledKey)
    refreshModel = ChatAccessExportRefresh(
      writer: writer,
      resolveFolder: { try await folderClient.resolveFolder() },
      isEnabled: { settings.isEnabled },
      build: { generatedAt, device, checkCancellation in
        try checkCancellation()
        let rows = try await database.read { db in try ChatExportRows.fetch(in: db) }
        try checkCancellation()
        let export = try GalavantChatExportBuilder.build(
          trips: rows.trips, entries: rows.entries, ideas: rows.ideas, stays: rows.stays,
          dayRegions: rows.dayRegions, regions: rows.regions, constraints: rows.constraints,
          alternativeGroups: rows.alternativeGroups, profiles: rows.profiles, planners: rows.planners,
          tasteNotes: rows.tasteNotes,
          generatedAt: generatedAt, device: device, calendar: Calendar.current,
          checkCancellation: checkCancellation
        )
        try checkCancellation()
        return try JSONEncoder().encode(export)
      },
      now: { date.now }
    )
    super.init()
    NotificationCenter.default.addObserver(self, selector: #selector(didEnterBackground),
      name: UIApplication.didEnterBackgroundNotification, object: nil)
  }

  isolated deinit { NotificationCenter.default.removeObserver(self) }

  var isRefreshing: Bool { refreshModel.isRefreshing }
  var lastExport: ChatAccessExportWriter.LastExport? { refreshModel.lastExport }

  var errorMessage: String? {
    switch refreshModel.lastOutcome {
    case .throttled: "The export was throttled. Try Refresh again."
    case .alreadyWriting: "An export is already being written. Try Refresh again."
    case .couldNotStartBackgroundTask: "Galavant couldn't start a background task for the export. Try Refresh again."
    case let .failed(error): error.localizedDescription
    case .written, .none: nil
    }
  }

  @objc private func didEnterBackground() {
    // Start the background task before this callback returns.
    Task.immediate { await refreshModel.appDidEnterBackground() }
  }

  func refresh() async { await refreshModel.refresh() }
}
