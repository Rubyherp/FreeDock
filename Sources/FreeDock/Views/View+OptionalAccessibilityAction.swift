import SwiftUI

extension View {
  /// Adds a named accessibility action only when `isEnabled`, so assistive
  /// technologies never offer a command the element cannot perform.
  @ViewBuilder
  func optionalAccessibilityAction(
    named name: String,
    isEnabled: Bool,
    action: @escaping () -> Void
  ) -> some View {
    if isEnabled {
      accessibilityAction(named: Text(name), action)
    } else {
      self
    }
  }
}
