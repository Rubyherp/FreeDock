import AppKit
import SwiftUI

extension DockPreferencesView {
  func behaviorSection(for dock: DockConfig) -> some View {
    settingsSection(
      title: "Behavior",
      symbol: "cursorarrow.motionlines"
    ) {
      settingRow("Auto-hide at screen edge") {
        Toggle("", isOn: autoHideBinding)
          .labelsHidden()
          .toggleStyle(.switch)
          .accessibilityLabel("Auto-hide at screen edge")
      }

      Divider()

      sliderRow(
        title: "Hide delay",
        value: autoHideDelayBinding,
        range: DockConfig.autoHideDelayRange,
        step: 0.1,
        valueText: String(format: "%.1f s", dock.autoHideDelay)
      )
      .disabled(!dock.autoHideWhenDocked)
      .opacity(dock.autoHideWhenDocked ? 1 : 0.48)
    }

  }
}
