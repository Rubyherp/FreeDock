import SwiftUI

/// A setting row's scope together with the pane it sits in.
///
/// Whether a row needs a scope chip is decided by comparing the two
/// (`PreferencesScope.needsChip(in:)`), so they travel as one value.
struct PreferencesRowScope: Hashable, Sendable {
  let scope: PreferencesScope
  let pane: PreferencesPane

  var needsChip: Bool {
    scope.needsChip(in: pane)
  }
}

extension PreferencesRowDescriptor {
  /// The row's scope and pane as the value the row builders and chip take.
  var rowScope: PreferencesRowScope {
    PreferencesRowScope(scope: scope, pane: pane)
  }
}

/// Names how far a setting reaches, for the rows that escape their pane's scope.
///
/// The window used to rely on containment alone: "Saved themes" and "Clear Recent
/// Files history" sat inside one dock's tab while changing app-wide state. A chip
/// on those rows is cheaper than a footnote and survives reorganisation.
struct PreferencesScopeChip: View {
  let rowScope: PreferencesRowScope

  var body: some View {
    Text(rowScope.scope.label)
      .font(.system(size: 10, weight: .medium))
      .textCase(.uppercase)
      .foregroundStyle(.secondary)
      .padding(.horizontal, 5)
      .padding(.vertical, 1)
      .background(.quaternary.opacity(0.6), in: Capsule())
      .accessibilityLabel("Applies to \(rowScope.scope.label)")
  }
}

extension DockPreferencesView {
  /// The row shape for a control that does not follow its pane's scope.
  ///
  /// Same layout as `settingRow`, with the scope chip beside the label — and no
  /// chip at all when the scope is the pane's default, so a dock pane stays
  /// quiet about the dock it is already editing.
  func scopedSettingRow(
    _ title: String,
    rowScope: PreferencesRowScope,
    @ViewBuilder control: () -> some View
  ) -> some View {
    HStack(spacing: 20) {
      HStack(spacing: 6) {
        Text(title)
        if rowScope.needsChip {
          PreferencesScopeChip(rowScope: rowScope)
        }
      }
      Spacer(minLength: 12)
      control()
    }
  }
}
