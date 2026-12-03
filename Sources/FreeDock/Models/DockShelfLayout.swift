import Foundation

/// One sizing model for both the fitting and overflowing shelf. Resizing must
/// not replace the scroll view or change its cross-axis padding at the threshold.
struct DockShelfLayout {
  static let appendTargetLength: Double = 36
  static let resizeHandleThickness: Double = 10

  let contentLength: Double
  let viewportLength: Double
  var overflows: Bool { contentLength > viewportLength }

  init(
    items: [DockItem], dynamicItems: [DockItem], iconSize: Double,
    spacing: Double, orientation: Orientation, availableLength: Double
  ) {
    let allItems = items + dynamicItems
    let hasSectionSeparator = !items.isEmpty && !dynamicItems.isEmpty
    let cellExtra = orientation == .horizontal ? 9.0 : 11.0
    let itemLength = allItems.reduce(0.0) { length, item in
      length + (item.isSeparator ? 8 : iconSize + cellExtra)
    }
    let sectionLength = hasSectionSeparator ? 8.0 : 0
    let gaps = allItems.count + (hasSectionSeparator ? 1 : 0)
    contentLength =
      allItems.isEmpty
      ? (orientation == .horizontal ? 216 : max(72, iconSize + 29))
      : itemLength + sectionLength + Self.appendTargetLength + Double(gaps) * spacing
    viewportLength = min(contentLength, max(40, availableLength))
  }
}
