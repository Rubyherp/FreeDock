import SwiftUI

extension DockPreferencesView {
  func iconsLayoutSection(for dock: DockConfig) -> some View {
    settingsSection(
      title: "Icons & Layout",
      symbol: "square.grid.3x3.fill"
    ) {
      sliderRow(
        title: "Icon size",
        value: iconSizeBinding,
        range: DockConfig.iconSizeRange,
        step: 1,
        valueText: "\(Int(dock.iconSize)) px"
      )

      Divider()

      settingRow("Magnification") {
        Toggle("", isOn: magnificationEnabledBinding)
          .labelsHidden()
          .toggleStyle(.switch)
          .accessibilityLabel("Magnification")
      }

      Divider()

      sliderRow(
        title: "Magnification scale",
        value: magnificationBinding,
        range: DockConfig.magnificationRange,
        step: 0.05,
        valueText: String(format: "%.2f×", dock.magnification)
      )
      .disabled(!dock.magnificationEnabled)
      .opacity(dock.magnificationEnabled ? 1 : 0.48)

      Divider()

      sliderRow(
        title: "Item spacing",
        value: itemSpacingBinding,
        range: DockConfig.itemSpacingRange,
        step: 1,
        valueText: "\(Int(dock.itemSpacing)) px"
      )

      Divider()

      settingRow("Running indicators") {
        Toggle("", isOn: runningIndicatorsBinding)
          .labelsHidden()
          .toggleStyle(.switch)
          .accessibilityLabel("Running indicators")
      }
    }

  }
}
