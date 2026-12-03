import SwiftUI

/// Shared by the live dock and its Settings preview.
struct DockShelfSurface: View {
  let appearance: DockAppearance
  let opacity: Double
  let blur: DockBlurStyle
  let cornerRadius: Double
  let shadowStrength: Double

  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
  }

  var body: some View {
    ZStack {
      if appearance == .glass && !reduceTransparency {
        material
        shape.fill(Color.primary.opacity(0.025))
      } else {
        shape.fill(fillColor)
      }
    }
    .opacity(reduceTransparency ? 1 : opacity)
    .overlay {
      shape.strokeBorder(
        borderColor.opacity(contrast == .increased ? 0.55 : 0.18),
        lineWidth: contrast == .increased ? 1.5 : 0.5
      )
    }
    .shadow(color: .black.opacity(0.12 * shadowStrength), radius: 12, y: 5)
    .shadow(color: .black.opacity(0.05 * shadowStrength), radius: 1, y: 1)
  }

  @ViewBuilder private var material: some View {
    switch blur {
    case .light: shape.fill(.ultraThinMaterial)
    case .regular: shape.fill(.thinMaterial)
    case .strong: shape.fill(.regularMaterial)
    }
  }

  private var fillColor: Color {
    switch appearance {
    case .glass: return Color(nsColor: .windowBackgroundColor)
    case .light: return Color(red: 0.97, green: 0.97, blue: 0.98)
    case .dark: return Color(red: 0.13, green: 0.13, blue: 0.15)
    }
  }

  private var borderColor: Color {
    appearance == .dark ? .white : .primary
  }
}
