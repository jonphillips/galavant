import CloudKit
import CloudSyncKit
import Dependencies
import GalavantSchema
import OSLog
import Observation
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
          try $0.bootstrapDatabase()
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
  var pendingBookingTripID: Trip.ID?

  func application(
    _ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    suspensionController = DatabaseSuspensionController(
      application: application,
      startSync: { _ = await GalavantCloudSync.startIfManuallyEnabled() }
    )
    chatExportModel = ChatExportModel(application: application)
    UNUserNotificationCenter.current().delegate = self
    return true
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

extension AppDelegate: @preconcurrency UNUserNotificationCenterDelegate {
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let tripID = (response.notification.request.content.userInfo["tripID"] as? String)
      .flatMap(UUID.init(uuidString:))
    Task { @MainActor [weak self] in self?.pendingBookingTripID = tripID }
    completionHandler()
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
