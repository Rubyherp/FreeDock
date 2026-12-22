import AppKit
import SwiftUI

extension DockPreferencesView {
  var configurationSection: some View {
    settingsSection(
      title: "Backup & Restore",
      symbol: "externaldrive.fill"
    ) {
      actionRow(
        title: "Export configuration",
        description:
          "Save every profile, dock, pinned item, and recent-file entry as a portable JSON backup.",
        buttonTitle: "Export…"
      ) {
        store.perform(.exportConfiguration)
      }

      Divider()

      actionRow(
        title: "Import configuration",
        description:
          "Replace the current setup from a FreeDock JSON backup. Your existing setup is preserved in the automatic recovery history.",
        buttonTitle: "Import…"
      ) {
        store.perform(.importConfiguration)
      }

      Divider()

      actionRow(
        title: "Restore last working configuration",
        description:
          "Recover the newest valid automatic backup if a recent change or damaged file caused a problem.",
        buttonTitle: "Restore…"
      ) {
        store.perform(.restoreLastWorkingConfiguration)
      }

      Divider()

      // This row moves one profile, not the whole configuration the pane otherwise backs up.
      actionRow(
        title: "Export current profile",
        description:
          "Share “\(store.activeProfileName)” with its docks, automation rules, custom artwork, and shortcut.",
        buttonTitle: "Export…",
        rowScope: PreferencesRowScope(scope: .profile, pane: .backups)
      ) {
        store.perform(.exportActiveProfile)
      }

      Divider()

      actionRow(
        title: "Import profile",
        description: "Add one profile without replacing your existing profiles or local history.",
        buttonTitle: "Import…",
        rowScope: PreferencesRowScope(scope: .profile, pane: .backups)
      ) {
        store.perform(.importProfile)
      }
    }
  }

}
