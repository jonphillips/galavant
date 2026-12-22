#if DEBUG
  import ChatAccessKit
  import Foundation

  enum UITestLaunch {
    static var isActive: Bool { CommandLine.arguments.contains("-GalavantUITest") }

    static var storeURL: URL {
      guard let name = ProcessInfo.processInfo.environment["GALAVANT_UITEST_STORE"],
        let id = UUID(uuidString: name)
      else { fatalError("GALAVANT_UITEST_STORE must be a UUID") }
      return FileManager.default.temporaryDirectory.appending(path: "GalavantUITest-\(id.uuidString).sqlite")
    }

    static var defaults: UserDefaults {
      guard let name = ProcessInfo.processInfo.environment["GALAVANT_UITEST_STORE"],
        let id = UUID(uuidString: name),
        let defaults = UserDefaults(suiteName: "com.jonphillips.galavant.uitest.\(id.uuidString)")
      else { fatalError("GALAVANT_UITEST_STORE must be a UUID") }
      return defaults
    }

    static func clearIdentityForNewStore() {
      guard !FileManager.default.fileExists(atPath: storeURL.path(percentEncoded: false)) else { return }
      defaults.removeObject(forKey: "currentPlannerID")
    }

    /// A test launch must not reach the real chat folder, even if the installed app has Chat Access on.
    static var chatAccessContainer: ChatAccessContainerClient {
      ChatAccessContainerClient(
        resolveFolder: { throw CocoaError(.featureUnsupported) },
        resolveAndCreateInbox: { throw CocoaError(.featureUnsupported) }
      )
    }

    static var screen: AppScreen? {
      guard isActive, let index = CommandLine.arguments.firstIndex(of: "-GalavantUITestScreen"),
        CommandLine.arguments.indices.contains(index + 1)
      else { return nil }
      return AppScreen(rawValue: CommandLine.arguments[index + 1])
    }
  }
#endif
