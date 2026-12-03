import SwiftUI

struct DockAppearanceOption: View {
  let appearance: DockAppearance
  let isSelected: Bool

  var body: some View {
    VStack(spacing: 10) {
      ZStack {
        RoundedRectangle(cornerRadius: 9)
          .fill(Color.primary.opacity(0.035))
        HStack(spacing: 5) {
          ForEach(0..<4) { _ in
            RoundedRectangle(cornerRadius: 4)
              .fill(
                appearance == .dark
                  ? Color.white.opacity(0.65)
                  : appearance == .light ? Color.black.opacity(0.3) : Color.primary.opacity(0.3)
              )
              .frame(width: 17, height: 20)
          }
        }
        .padding(8)
        .background {
          DockShelfSurface(
            appearance: appearance, opacity: 1, blur: .regular,
            cornerRadius: 10, shadowStrength: 0.5)
        }
      }
      .frame(height: 66)
      HStack(spacing: 5) {
        Text(appearance.displayName).font(.system(size: 12, weight: .medium))
        if isSelected {
          Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 11)).foregroundStyle(Color.accentColor)
        }
      }
    }
    .padding(8)
    .frame(maxWidth: .infinity)
    .background(
      Color.primary.opacity(isSelected ? 0.035 : 0), in: RoundedRectangle(cornerRadius: 12)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 12)
        .strokeBorder(
          isSelected ? Color.accentColor : Color.primary.opacity(0.09),
          lineWidth: isSelected ? 1.5 : 0.5)
    }
    .contentShape(RoundedRectangle(cornerRadius: 12))
  }
}
