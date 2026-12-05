import SwiftUI
import UniformTypeIdentifiers

extension DockContentView {
  @ViewBuilder
  var quickLaunchDockLayout: some View {
    if orientation == .horizontal {
      if panel.dockedEdgeForLayout == .top {
        VStack(alignment: .leading, spacing: 7) {
          quickLaunchItemsSurface
          quickLaunchSearchPanel
        }
        .padding(.top, configuredMagnificationHeadroom)
        .padding(.bottom, 10)
      } else {
        VStack(alignment: .leading, spacing: 7) {
          quickLaunchSearchPanel
          quickLaunchItemsSurface
        }
        .padding(.top, 10)
      }
    } else if panel.dockedEdgeForLayout == .right {
      HStack(alignment: .top, spacing: 7) {
        quickLaunchSearchPanel
        quickLaunchItemsSurface
      }
      .padding(
        .horizontal,
        configuredMagnificationHeadroom * 0.52
      )
    } else {
      HStack(alignment: .top, spacing: 7) {
        quickLaunchItemsSurface
        quickLaunchSearchPanel
      }
      .padding(
        .horizontal,
        configuredMagnificationHeadroom * 0.52
      )
    }
  }

  var quickLaunchSearchPanel: some View {
    quickLaunchSearchBar
      .padding(6)
      .background(dockSurface)
  }

  @ViewBuilder
  var quickLaunchItemsSurface: some View {
    if orientation == .horizontal {
      quickLaunchItems
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(dockSurface)
    } else {
      quickLaunchItems
        .padding(.horizontal, 7)
        .padding(.vertical, 8)
        .background(dockSurface)
    }
  }

  var quickLaunchItems: some View {
    ZStack {
      ScrollViewReader { proxy in
        let layout = DockShelfLayout(
          items: presentedItems, dynamicItems: [], iconSize: iconSize,
          spacing: state.itemSpacing, orientation: orientation,
          availableLength: (orientation == .horizontal
            ? visibleScreenSize.width : visibleScreenSize.height) - 100)
        DockShelfScrollView(
          orientation: orientation, viewportLength: layout.viewportLength,
          iconSize: iconSize, spacing: state.itemSpacing, headroom: 10
        ) { content }
        .onChange(of: selectedQuickLaunchItemID) { id in
          if let id { proxy.scrollTo(id, anchor: .center) }
        }
      }

      if quickLaunchResults.isEmpty, !presentedItems.isEmpty {
        Text(
          quickLaunchQuery.isEmpty
            ? "No launchable items"
            : "No matching items"
        )
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(chromeColor.opacity(0.76))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
          Capsule()
            .fill(chromeColor.opacity(0.10))
        )
        .accessibilityHidden(true)
      }
    }
  }

  var quickLaunchSearchBar: some View {
    VStack(spacing: 3) {
      HStack(spacing: 7) {
        QuickLaunchSearchField(
          text: $quickLaunchQuery,
          focusGeneration: state.quickLaunchFocusGeneration,
          placeholder: state.quickLaunchItems == nil
            ? "Search this dock" : "Search all profile docks",
          accessibilityLabel: "Search \(state.name)",
          accessibilityHelp:
            "Type to filter. Use arrow keys to choose, Return to open, and Escape to close.",
          accessibilityStatus: quickLaunchAccessibilityValue,
          onCommand: handleQuickLaunchCommand
        )
        .frame(height: 22)

        Text("\(quickLaunchResults.count)")
          .font(
            .system(
              size: 10,
              weight: .semibold,
              design: .rounded
            )
          )
          .foregroundStyle(chromeColor.opacity(0.55))
          .lineLimit(1)
      }

      HStack(spacing: 6) {
        Text(quickLaunchSelectionLabel)
          .lineLimit(1)
          .truncationMode(.middle)
        Spacer(minLength: 6)
        if selectedQuickLaunchResult != nil {
          Text("\(quickLaunchSelectionPositionText)  ↩ Open")
            .lineLimit(1)
        }
      }
      .font(.system(size: 10, weight: .medium))
      .foregroundStyle(chromeColor.opacity(0.58))
      .accessibilityHidden(true)
    }
    .frame(
      width: 228,
      height: 43
    )
    .padding(.horizontal, 9)
    .background(
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(chromeColor.opacity(0.075))
    )
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .stroke(chromeColor.opacity(0.13), lineWidth: 0.75)
        .allowsHitTesting(false)
    }
  }

  var quickLaunchSelectionLabel: String {
    if let selectedQuickLaunchResult {
      return selectedQuickLaunchResult.displayLabel
    }
    return quickLaunchQuery.isEmpty
      ? "No launchable items"
      : "No matching items"
  }

  var quickLaunchSelectionPositionText: String {
    guard let selectedQuickLaunchResult,
      let position = quickLaunchResultPosition(
        for: selectedQuickLaunchResult.id
      )
    else {
      return ""
    }
    return "\(position)/\(quickLaunchResults.count)"
  }

}
