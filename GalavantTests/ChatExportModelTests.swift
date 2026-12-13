import ChatAccessKit
import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import Testing

@testable import Galavant

@Suite(.serialized, .dependencies {
  try $0.bootstrapDatabase()
  $0.date = .constant(Date(timeIntervalSince1970: 1_000))
  $0.uuid = .incrementing
})
@MainActor
struct ChatExportModelTests {
  @Test func refreshWritesAnExportInGalavantFormatToTheInjectedFolder() async throws {
    let defaults = UserDefaults(suiteName: UUID().uuidString)!
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: home) }
    let folder = ChatAccessFolder(containerURL: home, isDevelopment: true)
    let client = ChatAccessContainerClient(resolveFolder: { folder }, resolveAndCreateInbox: { folder })

    await withDependencies {
      $0.chatAccessContainer = client
    } operation: {
      let model = ChatExportModel(defaults: defaults)
      await model.refresh()

      #expect(model.errorMessage == nil)
      #expect(model.lastExport?.date == Date(timeIntervalSince1970: 1_000))
    }

    let installationID = try #require(defaults.string(forKey: ChatAccessExportWriter.installationIDKey))
    let data = try Data(contentsOf: folder.exportsURL.appending(path: "\(installationID).json"))
    let export = try GalavantChatExport.decode(data)
    #expect(export.generatedAt == Date(timeIntervalSince1970: 1_000))
    #expect(export.device == "iPhone")
  }
}
