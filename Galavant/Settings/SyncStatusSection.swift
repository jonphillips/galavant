import CloudSyncKit
import GalavantSchema
import SwiftUI

/// The sync-health row at the top of Settings (docs/milestones/archive/M5-EXECUTION.md → M5-sync, slice
/// 3): a colored dot + one line saying whether CloudKit sync is live, local-only, or
/// broken — tappable to a small detail with the reason, pending count, and a "Try
/// again". When the gate is off, the row is the enable affordance.
struct SyncStatusSection: View {
  let model: SyncHealthModel
  @State private var showingDetail = false

  var body: some View {
    Section {
      Button {
        showingDetail = true
      } label: {
        HStack(spacing: 12) {
          SyncStatusDot(status: model.displayStatus)
          Text(model.displayStatus.summary)
            .foregroundStyle(.primary)
          Spacer(minLength: 8)
          Icon.disclosure.image
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
        }
      }
    } header: {
      Text("Sync")
    }
    .sheet(isPresented: $showingDetail) {
      SyncStatusDetailView(model: model)
    }
  }
}

/// The colored dot — the one glanceable "is sync healthy?" signal. Color is pure
/// presentation, so it lives here rather than on the domain-free `SyncDisplayStatus`.
private struct SyncStatusDot: View {
  let status: SyncDisplayStatus

  var body: some View {
    Circle()
      .fill(color)
      .frame(width: 10, height: 10)
      .accessibilityHidden(true)
  }

  private var color: Color {
    switch status {
    case .disabled: .secondary
    case .localOnly: .orange
    case .syncing, .downloading: .blue
    case .needsAttention, .checkFailed: .orange
    case .upToDate: .green
    case .error: .red
    }
  }
}

/// The tap-through detail: the human summary, the reason / pending count, and the
/// primary action — "Turn on sync" when the gate is off, "Try again" otherwise.
struct SyncStatusDetailView: View {
  let model: SyncHealthModel
  @Environment(\.dismiss) private var dismiss
  @State private var isConfirmingRestoreSyncEnablement = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          LabeledContent("Status", value: model.displayStatus.summary)
          if let detail = detailLine {
            VStack(alignment: .leading, spacing: 8) {
              Text("Details")
                .foregroundStyle(.secondary)
              Text(detail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
              // Borderless, so only the button copies: a default-style button in a Form
              // row makes the whole row its tap target, and the text above stays selectable.
              Button("Copy") { copySyncDetails(detail: detail) }
                .buttonStyle(.borderless)
            }
          }
        } footer: {
          Text(explanation)
        }

        if model.health.notUploadedCount > 0 {
          Section {
            ForEach(model.notUploadedRows) { row in
              HStack {
                VStack(alignment: .leading, spacing: 3) {
                  Text(row.title)
                  Text(row.detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Retry") {
                  Task { await model.retry(row) }
                }
                .disabled(row.primaryKeys.isEmpty || model.isRetrying(row))
                if model.isRetrying(row) {
                  ProgressView()
                }
              }
            }
            if let retryError = model.retryError {
              Text(retryError)
                .foregroundStyle(.red)
            }
          } header: {
            Text("Not uploaded")
          } footer: {
            Text("Retry sends the listed rows to iCloud again.")
          }
        }

        Section {
          Button {
            Task { await primaryAction() }
          } label: {
            HStack {
              Text(primaryActionTitle)
              if model.isStarting {
                Spacer()
                ProgressView()
              }
            }
          }
          .disabled(model.isStarting)
        }
      }
      .navigationTitle("Sync")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
      .alert("Turn On iCloud Sync?", isPresented: $isConfirmingRestoreSyncEnablement) {
        Button("Turn On Sync") { Task { await model.enableSyncButtonTapped() } }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("This device was restored from a backup. Turning sync on uploads that restored library to iCloud and to everyone you share with, overwriting what is there, and anything deleted since the backup comes back.\n\nIf you only wanted this device restored, keep sync off.")
      }
    }
  }

  /// The reason string / pending count, when there is one to show.
  private var detailLine: String? {
    switch model.displayStatus {
    case let .localOnly(reason): reason
    case let .syncing(pending): "\(pending) change\(pending == 1 ? "" : "s") uploading"
    case .downloading: "Downloading changes from iCloud"
    case let .needsAttention(notUploaded, notApplied, _):
      [
        notUploaded > 0 ? "\(notUploaded) not uploaded" : nil,
        notApplied > 0 ? "\(notApplied) couldn’t be saved here" : nil,
      ].compactMap(\.self).joined(separator: " · ")
    case let .error(message): message
    case let .checkFailed(message): message
    case .disabled, .upToDate: nil
    }
  }

  private func copySyncDetails(detail: String) {
    let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
    Pasteboard.copy("\(model.displayStatus.summary)\n\n\(detail)\n\nBuild: \(buildNumber)")
  }

  private var explanation: String {
    switch model.displayStatus {
    case .disabled:
      "Sync is off, so your ideas and trips stay on this device. Turn it on to share the same pool with your travel party over iCloud."
    case .localOnly:
      "Changes stay on this device until iCloud can sync. You and your travel party won’t see each other’s updates yet."
    case .syncing:
      "Uploading recent changes to iCloud."
    case .downloading:
      "Downloading changes from iCloud. A first sync of a large pool can take a while — iCloud drip-feeds it and it will finish on its own; keep this device on Wi-Fi and power."
    case .needsAttention:
      "Some changes haven’t reached iCloud, or changes from iCloud couldn’t be saved on this device. This clears once they sync; if it stays, something is stuck."
    case .checkFailed:
      "Sync is running, but Galavant couldn’t read which records have synced. Copy the details and send them along."
    case .upToDate:
      "Your ideas and trips are synced with your travel party over iCloud."
    case .error:
      "Sync hit an error. Try again — if it persists, check your iCloud account and network."
    }
  }

  private var primaryActionTitle: String {
    switch model.displayStatus {
    case .disabled: "Turn on iCloud sync"
    default: "Try again"
    }
  }

  private func primaryAction() async {
    switch model.displayStatus {
    case .disabled:
      if GalavantCloudSync.isDisabledByRestore() {
        isConfirmingRestoreSyncEnablement = true
      } else {
        await model.enableSyncButtonTapped()
      }
    default: await model.tryAgainButtonTapped()
    }
  }
}
