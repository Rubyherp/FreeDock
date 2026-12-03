import AppKit
import SwiftUI

extension DockPreferencesView {
  func permissionRow(
    _ presentation: PreferencesPermissionPresentation
  ) -> some View {
    HStack(alignment: .top, spacing: 13) {
      Image(
        systemName: permissionSymbol(
          for: presentation.permission
        )
      )
      .font(.system(size: 14, weight: .semibold))
      .foregroundStyle(.secondary)
      .frame(width: 28, height: 28)
      .background(
        Color.primary.opacity(0.055),
        in: RoundedRectangle(
          cornerRadius: 7,
          style: .continuous
        )
      )
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 3) {
        Text(
          permissionFeatureTitle(
            for: presentation.permission
          )
        )
        .fontWeight(.medium)

        Text("macOS permission: \(presentation.title)")
          .font(.caption2)
          .foregroundStyle(.secondary)

        Text(
          permissionDescription(
            for: presentation.permission
          )
        )
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      VStack(alignment: .trailing, spacing: 8) {
        permissionStatus(
          presentation
        )

        Button(presentation.actionTitle) {
          store.performPermissionAction(
            presentation.permission
          )
        }
        .controlSize(.small)
        .disabled(!presentation.isActionEnabled)
        .accessibilityLabel(
          "\(presentation.actionTitle) for FreeDock"
        )

        if presentation.status == .notGranted {
          Button("Open System Settings…") {
            store.openPermissionSettings(
              presentation.permission
            )
          }
          .buttonStyle(.link)
          .controlSize(.small)
          .accessibilityLabel(
            "Open \(presentation.title) settings"
          )
        }
      }
      .frame(minWidth: 190, alignment: .trailing)
    }
  }

  func permissionStatus(
    _ presentation: PreferencesPermissionPresentation
  ) -> some View {
    let color = permissionStatusColor(
      presentation.status
    )
    return Label(
      permissionStatusLabel(presentation.status),
      systemImage: permissionStatusSymbol(
        presentation.status
      )
    )
    .font(.caption.weight(.semibold))
    .foregroundStyle(color)
    .padding(.horizontal, 8)
    .padding(.vertical, 4)
    .background(color.opacity(0.11), in: Capsule())
    .accessibilityLabel(
      "\(presentation.title): \(permissionStatusLabel(presentation.status))"
    )
  }

  func permissionFeatureTitle(
    for permission: PreferencesPermissionKind
  ) -> String {
    switch permission {
    case .accessibility:
      return "Window switching"
    case .screenRecording:
      return "Window thumbnails"
    }
  }

  func permissionSymbol(
    for permission: PreferencesPermissionKind
  ) -> String {
    switch permission {
    case .accessibility:
      return "rectangle.stack.fill"
    case .screenRecording:
      return "rectangle.on.rectangle"
    }
  }

  func permissionDescription(
    for permission: PreferencesPermissionKind
  ) -> String {
    switch permission {
    case .accessibility:
      return
        "Required for window switching. Lets FreeDock find and bring forward an app’s windows across Desktops. It does not read what you type."
    case .screenRecording:
      return
        "Optional. Shows the current content of each window, including windows on other Desktops. Window switching still works without it. Each browser window reflects its selected tab; inactive tabs are not captured separately. macOS may require FreeDock to reopen after approval."
    }
  }

  func permissionStatusLabel(
    _ status: PreferencesPermissionStatus
  ) -> String {
    switch status {
    case .checking:
      return "Checking…"
    case .notGranted:
      return "Needs Access"
    case .granted:
      return "Granted"
    }
  }

  func permissionStatusSymbol(
    _ status: PreferencesPermissionStatus
  ) -> String {
    switch status {
    case .checking:
      return "ellipsis.circle.fill"
    case .notGranted:
      return "exclamationmark.circle.fill"
    case .granted:
      return "checkmark.circle.fill"
    }
  }

  func permissionStatusColor(
    _ status: PreferencesPermissionStatus
  ) -> Color {
    switch status {
    case .checking:
      return .secondary
    case .notGranted:
      return .orange
    case .granted:
      return .green
    }
  }

}
