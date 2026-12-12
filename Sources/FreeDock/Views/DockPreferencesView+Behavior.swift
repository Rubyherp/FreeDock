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

      sliderRow(
        title: "Reveal delay",
        value: Binding(
          get: { store.selectedDock?.revealDelay ?? 0.15 },
          set: { store.updateSelected(.revealDelay($0)) }),
        range: DockConfig.revealDelayRange, step: 0.05,
        valueText: String(format: "%.2f s", dock.revealDelay)
      )
      .disabled(!dock.autoHideWhenDocked)

      Toggle(
        "Hide in fullscreen apps",
        isOn: Binding(
          get: { store.selectedDock?.hideInFullscreen ?? false },
          set: { store.updateSelected(.hideInFullscreen($0)) }))

      scopedSettingRow(
        "Quick Launch searches all docks in this profile",
        scope: .profile,
        pane: .behavior
      ) {
        Toggle(
          "Quick Launch searches all docks in this profile",
          isOn: Binding(
            get: { store.selectedDock?.quickLaunchAllDocks ?? false },
            set: { store.updateSelected(.quickLaunchAllDocks($0)) })
        )
        .labelsHidden()
        // The row draws the visible label, so the control keeps its own.
        .accessibilityLabel("Quick Launch searches all docks in this profile")
      }
    }

  }
}
