import Foundation

/// The side of its source a floating panel opens on.
enum PanelPlacementSide: Equatable, Sendable {
  case above
  case below
  case left
  case right

  var opposite: PanelPlacementSide {
    switch self {
    case .above: return .below
    case .below: return .above
    case .left: return .right
    case .right: return .left
    }
  }

  /// Whether the panel stacks vertically above or below its source, so the
  /// panel's height is the extent that has to fit on this side.
  var stacksVertically: Bool {
    switch self {
    case .above, .below: return true
    case .left, .right: return false
    }
  }
}

/// Placement arithmetic shared by the panels that open beside the dock.
///
/// The caller resolves the side it would prefer (and, where it anchors to a
/// specific card, the source rect to grow from); this type owns the capacity
/// check, the flip to the opposite side, the fit to the available extent and
/// the clamp back inside the visible frame.
struct PanelPlacementGeometry: Equatable, Sendable {
  struct Placement: Equatable, Sendable {
    let frame: CGRect
    let side: PanelPlacementSide
  }

  let minimumUsableSize: CGSize
  var gap: CGFloat
  var inset: CGFloat

  /// The side a floating dock's panels should open on when the dock has no
  /// explicit screen edge: away from the screen boundary the dock sits nearest.
  static func preferredSide(
    dockFrame: CGRect,
    visibleFrame: CGRect,
    orientation: Orientation
  ) -> PanelPlacementSide {
    if orientation == .horizontal {
      return dockFrame.midY <= visibleFrame.midY
        ? .above
        : .below
    }
    return dockFrame.midX <= visibleFrame.midX
      ? .right
      : .left
  }

  func placement(
    size requestedSize: CGSize,
    sourceRect: CGRect,
    preferredSide: PanelPlacementSide,
    visibleFrame: CGRect
  ) -> Placement {
    let visibleFrame = visibleFrame.standardized
    let availableFrame = Self.insetFrame(
      visibleFrame,
      by: max(0, inset)
    )
    let boundedSize = CGSize(
      width: min(
        max(1, Self.finite(requestedSize.width, fallback: 1)),
        max(1, availableFrame.width)
      ),
      height: min(
        max(1, Self.finite(requestedSize.height, fallback: 1)),
        max(1, availableFrame.height)
      )
    )
    let gap = max(0, gap)
    let preferredCapacity = availableExtent(
      on: preferredSide,
      from: sourceRect,
      in: availableFrame,
      gap: gap
    )
    let oppositeCapacity = availableExtent(
      on: preferredSide.opposite,
      from: sourceRect,
      in: availableFrame,
      gap: gap
    )
    let requestedExtent = extent(
      of: boundedSize,
      on: preferredSide
    )
    let side =
      preferredCapacity < requestedExtent
        && oppositeCapacity > preferredCapacity
      ? preferredSide.opposite
      : preferredSide
    let fittedSize = fittedSize(
      boundedSize,
      on: side,
      capacity: availableExtent(
        on: side,
        from: sourceRect,
        in: availableFrame,
        gap: gap
      )
    )
    let frame = clamped(
      candidateFrame(
        size: fittedSize,
        sourceRect: sourceRect,
        side: side,
        gap: gap
      ),
      to: availableFrame
    )
    return Placement(frame: frame, side: side)
  }

  private func fittedSize(
    _ size: CGSize,
    on side: PanelPlacementSide,
    capacity: CGFloat
  ) -> CGSize {
    var result = size
    let minimumExtent = min(
      extent(of: size, on: side),
      extent(of: minimumUsableSize, on: side)
    )
    guard capacity >= minimumExtent else { return result }
    switch side {
    case .above, .below:
      result.height = min(size.height, max(1, capacity))
    case .left, .right:
      result.width = min(size.width, max(1, capacity))
    }
    return result
  }

  private func extent(
    of size: CGSize,
    on side: PanelPlacementSide
  ) -> CGFloat {
    side.stacksVertically ? size.height : size.width
  }

  private func candidateFrame(
    size: CGSize,
    sourceRect: CGRect,
    side: PanelPlacementSide,
    gap: CGFloat
  ) -> CGRect {
    switch side {
    case .above:
      return CGRect(
        x: sourceRect.midX - size.width / 2,
        y: sourceRect.maxY + gap,
        width: size.width,
        height: size.height
      )
    case .below:
      return CGRect(
        x: sourceRect.midX - size.width / 2,
        y: sourceRect.minY - gap - size.height,
        width: size.width,
        height: size.height
      )
    case .left:
      return CGRect(
        x: sourceRect.minX - gap - size.width,
        y: sourceRect.midY - size.height / 2,
        width: size.width,
        height: size.height
      )
    case .right:
      return CGRect(
        x: sourceRect.maxX + gap,
        y: sourceRect.midY - size.height / 2,
        width: size.width,
        height: size.height
      )
    }
  }

  private func availableExtent(
    on side: PanelPlacementSide,
    from sourceRect: CGRect,
    in bounds: CGRect,
    gap: CGFloat
  ) -> CGFloat {
    switch side {
    case .above:
      return max(0, bounds.maxY - sourceRect.maxY - gap)
    case .below:
      return max(0, sourceRect.minY - gap - bounds.minY)
    case .left:
      return max(0, sourceRect.minX - gap - bounds.minX)
    case .right:
      return max(0, bounds.maxX - sourceRect.maxX - gap)
    }
  }

  private static func insetFrame(
    _ frame: CGRect,
    by requestedInset: CGFloat
  ) -> CGRect {
    let horizontalInset = min(
      requestedInset,
      max(0, (frame.width - 1) / 2)
    )
    let verticalInset = min(
      requestedInset,
      max(0, (frame.height - 1) / 2)
    )
    return frame.insetBy(
      dx: horizontalInset,
      dy: verticalInset
    )
  }

  private func clamped(
    _ frame: CGRect,
    to bounds: CGRect
  ) -> CGRect {
    var frame = frame
    frame.origin.x = min(
      max(frame.minX, bounds.minX),
      max(bounds.minX, bounds.maxX - frame.width)
    )
    frame.origin.y = min(
      max(frame.minY, bounds.minY),
      max(bounds.minY, bounds.maxY - frame.height)
    )
    return frame
  }

  private static func finite(
    _ value: CGFloat,
    fallback: CGFloat
  ) -> CGFloat {
    value.isFinite ? value : fallback
  }
}
