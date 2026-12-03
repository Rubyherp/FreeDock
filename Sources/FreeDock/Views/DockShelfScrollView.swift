import SwiftUI

struct DockShelfScrollView<Content: View>: View {
  let orientation: Orientation
  let viewportLength: Double
  let iconSize: Double
  let spacing: Double
  let headroom: Double
  @ViewBuilder let content: () -> Content

  var body: some View {
    if orientation == .horizontal {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: spacing, content: content)
          .fixedSize()
          .padding(.top, headroom)
      }
      .frame(width: viewportLength, height: iconSize + 11 + headroom)
      .padding(.top, -headroom)
    } else {
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: spacing, content: content)
          .fixedSize()
          .padding(.horizontal, headroom * 0.52)
      }
      .frame(width: iconSize + 11 + headroom * 1.04, height: viewportLength)
      .padding(.horizontal, -headroom * 0.52)
    }
  }
}
