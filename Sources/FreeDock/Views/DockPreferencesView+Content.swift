import AppKit
import SwiftUI

extension DockPreferencesView {
  func contentSection(for dock: DockConfig) -> some View {
    settingsSection(
      title: "Content",
      symbol: "square.grid.3x3.fill"
    ) {
      let canAddRecentFilesStack =
        DockItemPlanner.planAdding(
          smartStack: .recentFiles,
          to: dock.items
        ).addedCount > 0
      let canAddDownloadsStack =
        DockItemPlanner.planAdding(
          smartStack: .downloads,
          to: dock.items
        ).addedCount > 0
      let canAddTrash =
        DockItemPlanner.planAddingTrash(
          to: dock.items
        ).addedCount > 0

      VStack(alignment: .leading, spacing: 5) {
        settingRow("Recent & running apps") {
          Toggle("", isOn: dynamicApplicationsBinding)
            .labelsHidden()
            .toggleStyle(.switch)
            .accessibilityLabel("Recent and running apps")
        }
        Text(
          "Adds unpinned running apps first, followed by apps recently observed by FreeDock. History stays local."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      }

      Divider()

      settingRow("Maximum apps") {
        Stepper(
          "\(dock.dynamicApplicationLimit)",
          value: dynamicApplicationLimitBinding,
          in: 1...10
        )
        .frame(width: 90)
      }
      .disabled(!dock.showDynamicApplications)
      .opacity(dock.showDynamicApplications ? 1 : 0.48)

      Divider()

      actionRow(
        title: "Trash",
        description: "Open Trash, move dropped files into it, or empty it after confirmation.",
        buttonTitle: canAddTrash ? "Add" : "Added",
        isDisabled: !canAddTrash
      ) {
        store.perform(.addTrash(dock.id))
      }

      Divider()

      actionRow(
        title: "Recent Files stack",
        description: "Shows documents opened through FreeDock. History stays local on this Mac.",
        buttonTitle: canAddRecentFilesStack ? "Add" : "Added",
        isDisabled: !canAddRecentFilesStack
      ) {
        store.perform(
          .addSmartStack(dock.id, .recentFiles)
        )
      }

      Divider()

      actionRow(
        title: "Downloads stack",
        description:
          "Keeps your current Downloads folder one click away and updates automatically.",
        buttonTitle: canAddDownloadsStack ? "Add" : "Added",
        isDisabled: !canAddDownloadsStack
      ) {
        store.perform(
          .addSmartStack(dock.id, .downloads)
        )
      }

      Divider()

      actionRow(
        title: "Add files or folders",
        description:
          "Pin applications and documents, or add a folder stack that stays in sync with Finder.",
        buttonTitle: "Add…"
      ) {
        store.perform(.addDockItems(dock.id))
      }

      Divider()

      actionRow(
        title: "Import from macOS Dock",
        description:
          "Append pinned apps that aren’t already here. Existing apps and separators stay unchanged.",
        buttonTitle: "Import…"
      ) {
        store.perform(.importSystemDockApps(dock.id))
      }

      Divider()

      actionRow(
        title: "Clear Recent Files history",
        description: "Removes FreeDock’s local recent-file list without deleting any files.",
        buttonTitle: "Clear…"
      ) {
        store.perform(.clearRecentFiles)
      }
    }

  }
}
