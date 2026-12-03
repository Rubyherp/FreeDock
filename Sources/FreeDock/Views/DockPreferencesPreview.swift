import AppKit
import SwiftUI

struct DockPreferencesPreview: View {
  let dock: DockConfig

  private var vertical: Bool { dock.orientation == .vertical }
  private var iconSize: Double { max(12, dock.iconSize * (vertical ? 0.22 : 0.65)) }
  private var previewItems: [DockItem] {
    Array(dock.items.filter { !$0.isSeparator }.prefix(vertical ? 4 : 5))
  }

  var body: some View {
    ZStack(alignment: vertical ? .leading : .bottom) {
      RoundedRectangle(cornerRadius: 14)
        .fill(Color(nsColor: .underPageBackgroundColor).opacity(0.5))

      // A quiet desktop context makes the actual shelf material readable.
      VStack(alignment: .leading, spacing: 8) {
        RoundedRectangle(cornerRadius: 5)
          .fill(Color.primary.opacity(0.045))
          .frame(width: 150, height: 9)
        RoundedRectangle(cornerRadius: 5)
          .fill(Color.primary.opacity(0.025))
          .frame(width: 100, height: 7)
        Spacer()
      }
      .padding(22)
      .padding(.leading, vertical ? 65 : 0)
      .accessibilityHidden(true)

      if previewItems.isEmpty {
        VStack(spacing: 8) {
          Image(systemName: "plus.app")
            .font(.system(size: 26, weight: .light))
          Text("Add a few favorites to make it yours")
            .font(.callout)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        shelf
          .padding(vertical ? .leading : .bottom, 18)
          .frame(
            maxWidth: .infinity, maxHeight: .infinity,
            alignment: vertical ? .leading : .bottom)
      }

      VStack {
        HStack {
          Spacer()
          Text("LIVE PREVIEW")
            .font(.system(size: 9, weight: .medium))
            .tracking(1.2)
            .foregroundStyle(.tertiary)
        }
        Spacer()
      }
      .padding(16)
    }
    .frame(height: 154)
    .overlay {
      RoundedRectangle(cornerRadius: 14)
        .strokeBorder(Color.primary.opacity(0.05), lineWidth: 0.5)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "Live preview of \(dock.name), \(dock.appearance.displayName), \(Int(dock.iconSize)) pixel icons, \(vertical ? "vertical" : "horizontal")"
    )
  }

  private var shelf: some View {
    Group {
      if vertical {
        VStack(spacing: min(8, dock.itemSpacing)) { icons }
      } else {
        HStack(spacing: min(12, dock.itemSpacing)) { icons }
      }
    }
    .padding(10)
    .background {
      DockShelfSurface(
        appearance: dock.appearance, opacity: dock.surfaceOpacity,
        blur: dock.blurStyle, cornerRadius: dock.cornerRadius * 0.65,
        shadowStrength: dock.shadowStrength
      )
    }
    .padding(.horizontal, vertical ? 18 : 12)
  }

  private var icons: some View {
    ForEach(previewItems) { item in
      VStack(spacing: 4) {
        Image(nsImage: DockItemPresentation.resolve(item).icon)
          .resizable()
          .frame(width: iconSize, height: iconSize)
        if !vertical && dock.showRunningIndicators {
          Circle().fill(Color.primary.opacity(0.5)).frame(width: 3, height: 3)
        }
      }
    }
  }
}
