import AppKit
import SwiftUI

extension DockPreferencesView {
  @ViewBuilder
  func appearanceSection(for dock: DockConfig) -> some View {
    settingsSection(title: "Appearance", symbol: "paintbrush") {
      HStack(spacing: 12) {
        ForEach(DockAppearance.allCases, id: \.self) { appearance in
          Button {
            appearanceBinding.wrappedValue = appearance
          } label: {
            DockAppearanceOption(appearance: appearance, isSelected: dock.appearance == appearance)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(appearance.displayName + " appearance")
          .accessibilityAddTraits(dock.appearance == appearance ? .isSelected : [])
        }
      }
      .padding(.bottom, 6)
      sliderRow(
        title: "Opacity", value: surfaceOpacityBinding,
        range: DockConfig.surfaceOpacityRange, step: 0.05,
        valueText: String(format: "%.0f%%", dock.surfaceOpacity * 100))
    }

    settingsSection(title: "Fine-tuning", symbol: "slider.horizontal.3") {
      DisclosureGroup(
        isExpanded: Binding(
          get: { isSearching || expandedAppearanceDetails },
          set: { expandedAppearanceDetails = $0 }
        )
      ) {
        VStack(spacing: 16) {
          settingRow("Glass blur") {
            Picker("Glass blur", selection: blurStyleBinding) {
              ForEach(DockBlurStyle.allCases, id: \.self) { style in
                Text(style.displayName).tag(style)
              }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 250)
          }
          .disabled(dock.appearance != .glass)
          .opacity(dock.appearance == .glass ? 1 : 0.48)

          Divider()

          sliderRow(
            title: "Corner radius",
            value: cornerRadiusBinding,
            range: DockConfig.cornerRadiusRange,
            step: 1,
            valueText: "\(Int(dock.cornerRadius)) px"
          )

          Divider()

          sliderRow(
            title: "Shadow",
            value: shadowStrengthBinding,
            range: DockConfig.shadowStrengthRange,
            step: 0.05,
            valueText: String(format: "%.0f%%", dock.shadowStrength * 100)
          )
          Divider()
          VStack(alignment: .leading, spacing: 5) {
            // Themes are stored once for every dock, so this row leaves the dock's scope.
            scopedSettingRow(
              "Saved themes",
              rowScope: PreferencesRowScope(scope: .application, pane: .appearance)
            ) {
              Menu {
                ForEach(store.themes) { theme in
                  Button(theme.name) {
                    store.perform(
                      .applyDockTheme(
                        themeID: theme.id,
                        dockID: dock.id
                      )
                    )
                  }
                }
              } label: {
                Text(
                  store.themes.isEmpty
                    ? "No Saved Themes"
                    : "Apply Theme"
                )
                .frame(minWidth: 108)
              }
              .disabled(store.themes.isEmpty)

              Button {
                store.perform(.saveDockTheme(dock.id))
              } label: {
                Image(systemName: "plus")
              }
              .help("Save the current appearance as a theme")
              .accessibilityLabel("Save current appearance theme")

              if !store.themes.isEmpty {
                Menu {
                  ForEach(store.themes) { theme in
                    Button(
                      "Delete \(theme.name)…",
                      role: .destructive
                    ) {
                      store.perform(
                        .deleteDockTheme(theme.id)
                      )
                    }
                  }
                } label: {
                  Image(systemName: "ellipsis.circle")
                }
                .help("Manage saved themes")
                .accessibilityLabel("Manage saved themes")
              }
            }
            Text(
              "Themes reuse style, opacity, blur, corners, and shadow without changing dock contents or behavior."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
          }

        }.padding(.top, 16)
      } label: {
        VStack(alignment: .leading, spacing: 3) {
          Text("Details & saved themes")
          Text("Blur, corners, shadows, and reusable styles.")
            .font(.caption).foregroundStyle(.secondary)
        }
      }
    }
  }
}
