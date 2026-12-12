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

      Text("Pinned items").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
      if dock.items.isEmpty {
        Text("No pinned items yet").foregroundStyle(.secondary)
      } else {
        List {
          ForEach(dock.items) { item in
            HStack {
              Image(nsImage: DockItemPresentation.resolve(item).icon)
                .resizable().frame(width: 24, height: 24)
              TextField(
                "Label",
                text: Binding(
                  get: {
                    item.label
                      ?? (item.isSeparator
                        ? "Separator" : QuickLaunchSearch.displayLabel(for: item))
                  },
                  set: { label in
                    var items = dock.items
                    guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
                    items[index].label = label
                    store.perform(.replaceItems(dock.id, items))
                  }))
              Button {
                movePinnedItem(item.id, in: dock, by: -1)
              } label: {
                Image(systemName: "chevron.up")
              }
              .disabled(dock.items.first?.id == item.id)
              .accessibilityLabel("Move item earlier")
              Button {
                movePinnedItem(item.id, in: dock, by: 1)
              } label: {
                Image(systemName: "chevron.down")
              }
              .disabled(dock.items.last?.id == item.id)
              .accessibilityLabel("Move item later")
              Button {
                store.perform(.replaceItems(dock.id, dock.items.filter { $0.id != item.id }))
              } label: {
                Image(systemName: "minus.circle")
              }
              .buttonStyle(.borderless).accessibilityLabel("Remove \(item.label ?? "item")")
            }
          }
          .onMove { source, destination in
            var items = dock.items
            items.move(fromOffsets: source, toOffset: destination)
            store.perform(.replaceItems(dock.id, items))
          }
        }
        .frame(height: min(280, CGFloat(dock.items.count * 38 + 12)))
      }

      Divider()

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

      // One recent-file list serves every dock, so this action leaves the dock's scope.
      actionRow(
        title: "Clear Recent Files history",
        description: "Removes FreeDock’s local recent-file list without deleting any files.",
        buttonTitle: "Clear…",
        scope: .application,
        pane: .content
      ) {
        store.perform(.clearRecentFiles)
      }

      actionRow(
        title: "Import macOS Dock folders",
        description: "Append pinned folders and stacks from the macOS Dock.", buttonTitle: "Import…"
      ) {
        store.perform(.importSystemDockFolders(dock.id))
      }
    }

  }

  private func movePinnedItem(_ id: UUID, in dock: DockConfig, by offset: Int) {
    var items = dock.items
    guard let index = items.firstIndex(where: { $0.id == id }),
      items.indices.contains(index + offset)
    else { return }
    items.swapAt(index, index + offset)
    store.perform(.replaceItems(dock.id, items))
  }

}
