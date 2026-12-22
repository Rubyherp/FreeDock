import AppKit
import SwiftUI

extension DockPreferencesView {
  var generalSection: some View {
    settingsSection(
      title: "General",
      symbol: "gearshape.fill"
    ) {
      HStack(alignment: .top, spacing: 18) {
        VStack(alignment: .leading, spacing: 3) {
          Text("Launch at login")
          Text(
            "Start FreeDock automatically after you sign in to this Mac."
          )
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)

          if let error = store.launchAtLoginState.errorMessage {
            Text(error)
              .font(.caption)
              .foregroundStyle(.red)
              .fixedSize(horizontal: false, vertical: true)
          } else if store.launchAtLoginState.needsApproval {
            Button("Open Login Items Settings…") {
              store.openLoginItemsSettings()
            }
            .buttonStyle(.link)
            .controlSize(.small)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        VStack(alignment: .trailing, spacing: 5) {
          Toggle("Launch at login", isOn: launchAtLoginBinding)
            .labelsHidden()
            .toggleStyle(.switch)
            .disabled(!store.launchAtLoginState.canChange)
          Text(store.launchAtLoginState.statusLabel)
            .font(.caption2)
            .foregroundStyle(
              store.launchAtLoginState.needsApproval
                ? Color.orange
                : Color.secondary
            )
        }
      }

      Divider()

      shortcutRow(for: .showHideDocks)

      Divider()

      shortcutRow(for: .quickLaunch)

      Divider()

      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 3) {
          // Profile shortcuts are global, which is why they sit on an app-wide pane.
          HStack(spacing: 6) {
            Text("Switch profiles")
            PreferencesScopeChip(rowScope: PreferencesRowScope(scope: .profile, pane: .general))
          }
          Text(
            "Assign a global shortcut to each workflow. Press Delete while recording to clear one."
          )
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        }

        ForEach(store.profiles) { profile in
          profileShortcutRow(profile)
        }
      }

      if let error = store.shortcutError {
        Divider()

        Label(error, systemImage: "exclamationmark.triangle.fill")
          .font(.caption)
          .foregroundStyle(.orange)
          .frame(maxWidth: .infinity, alignment: .leading)
      }

      Divider()

      HStack {
        Text("Click a shortcut, then type a new key combination.")
          .font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
        Button("Restore Defaults") {
          store.resetGlobalShortcuts()
        }
        .controlSize(.small)
      }
    }
  }

  func shortcutRow(for action: GlobalShortcutAction) -> some View {
    HStack(spacing: 18) {
      VStack(alignment: .leading, spacing: 3) {
        Text(action.title)
        Text(shortcutDescription(for: action))
          .font(.caption)
          .foregroundStyle(.secondary)
        if let warning = store.shortcutRegistrationWarnings[action.title] {
          Label(warning, systemImage: "exclamationmark.triangle.fill")
            .font(.caption).foregroundStyle(.orange)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      ShortcutRecorderButton(
        shortcut: store.globalShortcuts.shortcut(for: action)
      ) { shortcut in
        store.updateGlobalShortcut(shortcut, for: action)
      }
      .frame(width: 135, height: 26)
    }
  }

  func shortcutDescription(
    for action: GlobalShortcutAction
  ) -> String {
    switch action {
    case .showHideDocks:
      return "Toggle every dock in the active profile."
    case .quickLaunch:
      return "Search and open items from the nearest dock."
    }
  }

  func profileShortcutRow(_ profile: DockProfile) -> some View {
    HStack(spacing: 18) {
      HStack(spacing: 7) {
        Image(
          systemName: profile.id == store.activeProfileID
            ? "checkmark.circle.fill"
            : "circle"
        )
        .foregroundStyle(
          profile.id == store.activeProfileID
            ? Color.accentColor
            : Color.secondary)
        Text(profile.name)
          .lineLimit(1)
        if let warning = store.shortcutRegistrationWarnings[profile.id.uuidString] {
          Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange).help(warning)
            .accessibilityLabel(warning)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      ShortcutRecorderButton(
        optionalShortcut: store.globalShortcuts.shortcut(
          forProfile: profile.id
        )
      ) { shortcut in
        store.updateProfileShortcut(shortcut, for: profile.id)
      }
      .frame(width: 135, height: 26)
    }
    .padding(.leading, 10)
  }

}
