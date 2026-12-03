import SwiftUI

extension DockPreferencesView {
  func reuseSection(for dock: DockConfig) -> some View {
    settingsSection(
      title: "Reuse & Reset",
      symbol: "arrow.triangle.2.circlepath"
    ) {
      actionRow(
        title: "Reset to defaults",
        description: "Restore this dock’s standard appearance and behavior.",
        buttonTitle: "Reset…"
      ) {
        store.perform(.resetDockSettings(dock.id))
      }

      Divider()

      actionRow(
        title: "Copy to other docks",
        description: "Apply these settings to every other dock in this profile.",
        buttonTitle: "Copy…",
        isDisabled: !store.canCopySelectedDockSettings
      ) {
        store.perform(.copyDockSettingsToAll(dock.id))
      }
    }
  }
}
