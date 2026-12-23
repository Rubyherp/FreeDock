import AppKit
import SwiftUI

extension DockPreferencesView {
  func permissionRow(
    _ presentation: PreferencesPermissionPresentation
  ) -> some View {
    HStack(alignment: .top, spacing: 13) {
      Image(
        systemName: presentation.permission.symbol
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
        Text(presentation.permission.featureTitle)
          .fontWeight(.medium)

        Text("macOS permission: \(presentation.title)")
          .font(.caption2)
          .foregroundStyle(.secondary)

        Text(presentation.permission.featureDescription)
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
    let color = presentation.status.color
    return Label(
      presentation.status.label,
      systemImage: presentation.status.symbol
    )
    .font(.caption.weight(.semibold))
    .foregroundStyle(color)
    .padding(.horizontal, 8)
    .padding(.vertical, 4)
    .background(color.opacity(0.11), in: Capsule())
    .accessibilityLabel(
      "\(presentation.title): \(presentation.status.label)"
    )
  }
}
