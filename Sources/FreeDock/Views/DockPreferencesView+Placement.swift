import SwiftUI

extension DockPreferencesView {
  func placementSection(for dock: DockConfig) -> some View {
    settingsSection(
      title: "Placement",
      symbol: "display.2"
    ) {
      VStack(alignment: .leading, spacing: 5) {
        settingRow("Display") {
          Picker(
            "Display",
            selection: displaySelectionBinding(for: dock)
          ) {
            Text("Automatic").tag(UUID?.none)

            ForEach(store.displays) { display in
              Text(store.displayLabel(for: display))
                .tag(Optional(display.id))
            }

            if let placement = dock.displayPlacement,
              !store.isDisplayConnected(placement.displayID)
            {
              Label(
                "\(placement.displayName ?? "Display") — Not Connected",
                systemImage: "exclamationmark.triangle.fill"
              )
              .tag(Optional(placement.displayID))
              .disabled(true)
            }
          }
          .labelsHidden()
          .pickerStyle(.menu)
          .frame(width: 250)
        }

        Text(displayHelpText(for: dock))
          .font(.caption)
          .foregroundStyle(
            isPreferredDisplayUnavailable(for: dock)
              ? Color.orange
              : Color.secondary
          )
      }

      Divider()

      settingRow("Orientation") {
        Picker("Orientation", selection: orientationBinding) {
          Label("Horizontal", systemImage: "rectangle.split.3x1").tag(Orientation.horizontal)
          Label("Vertical", systemImage: "rectangle.split.1x2").tag(Orientation.vertical)
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .frame(width: 250)
      }
    }

  }
}
