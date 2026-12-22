import CloudKit
import CloudSyncKit
import Dependencies
import GalavantSchema
import OSLog
import Observation
import Sharing
import SQLiteData
import SwiftUI
import UserNotifications

@main
struct GalavantApp: App {
  @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate

  init() {
    let gate = SyncStartGate()
    do {
      try gate.performExpiringBootstrap {
        try prepareDependencies {
          $0.syncStartGate = gate
          #if DEBUG
            if UITestLaunch.isActive {
              UITestLaunch.clearIdentityForNewStore()
              $0.defaultAppStorage = UITestLaunch.defaults
              $0.chatAccessContainer = UITestLaunch.chatAccessContainer
              try $0.bootstrapDatabase(path: UITestLaunch.storeURL.path(percentEncoded: false), syncMode: .disabled)
            } else {
              try $0.bootstrapDatabase()
            }
          #else
            try $0.bootstrapDatabase()
          #endif
        }
      }
    } catch {
      if gate.shouldExitBootstrap(for: error) {
        Logger(subsystem: "com.jonphillips.galavant", category: "Bootstrap")
          .notice("Bootstrap expired and database setup was interrupted; exiting for a clean launch")
        exit(0)
      }
      fatalError("Database bootstrap failed: \(error)")
    }
    // Mirror the dev launch-arg into persistent defaults so the gate survives an icon
    // relaunch or a hand-back from the share extension (the "enablement trap").
    GalavantCloudSync.persistManualEnablementFromLaunchEnvironment()
    // The engine was constructed stopped; start it only if the gate is on and iCloud
    // is available. Cold-launch `start()` also drains any pending changes a share
    // extension left behind while the app wasn't running.
    Task { _ = await GalavantCloudSync.startIfManuallyEnabled() }
    #if DEBUG
      DemoFixtures.seedIfRequested()
    #endif
  }

  var body: some Scene {
    WindowGroup {
      AppContainer()
        .environment(appDelegate.chatExportModel)
        .environment(appDelegate)
    }
  }
}

@Observable
@MainActor
final class AppDelegate: UIResponder, UIApplicationDelegate {
  private var suspensionController: DatabaseSuspensionController?
  private(set) var chatExportModel: ChatExportModel!

  func application(
    _ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    suspensionController = DatabaseSuspensionController(
      application: application,
      startSync: { _ = await GalavantCloudSync.startIfManuallyEnabled() }
    )
    chatExportModel = ChatExportModel()
    removeLegacyBookingNotificationsOnce()
    return true
  }

  private func removeLegacyBookingNotificationsOnce() {
    let key = "bookingOpensNotificationsRemoved"
    guard !UserDefaults.standard.bool(forKey: key) else { return }
    UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
      let identifiers = requests.map(\.identifier).filter { $0.hasPrefix("booking-opens.") }
      UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
      UserDefaults.standard.set(true, forKey: key)
    }
  }

  func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(
      name: "Default Configuration",
      sessionRole: connectingSceneSession.role
    )
    configuration.delegateClass = SceneDelegate.self
    return configuration
  }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  @Dependency(\.defaultSyncEngine) var syncEngine
  @Dependency(\.syncEngineAvailable) var syncEngineAvailable

  func windowScene(
    _ windowScene: UIWindowScene,
    userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata
  ) {
    guard syncEngineAvailable else { return }
    Task {
      try await syncEngine.acceptShare(metadata: cloudKitShareMetadata)
    }
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard syncEngineAvailable, let cloudKitShareMetadata = connectionOptions.cloudKitShareMetadata
    else { return }
    Task {
      try await syncEngine.acceptShare(metadata: cloudKitShareMetadata)
    }
  }
}
