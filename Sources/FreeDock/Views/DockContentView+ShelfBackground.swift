import SwiftUI

extension DockContentView {
  var dockSurface: some View {
    DockShelfSurface(
      appearance: state.appearance,
      opacity: state.surfaceOpacity,
      blur: state.blurStyle,
      cornerRadius: surfaceCornerRadius,
      shadowStrength: state.shadowStrength
    )
  }
}
