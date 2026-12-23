import Foundation

typealias WindowPreviewPanelSide = PanelPlacementSide

struct WindowPreviewPanelPlacement: Equatable, Sendable {
  let frame: CGRect
  let side: WindowPreviewPanelSide
}

enum WindowPreviewPanelGeometry {
  private static let minimumUsableSize = CGSize(
    width: 260,
    height: 140
  )

  static func placement(
    size requestedSize: CGSize,
    sourceRect: CGRect,
    dockFrame: CGRect,
    visibleFrame: CGRect,
    orientation: Orientation,
    dockedEdge: DockScreenEdge? = nil,
    gap: CGFloat = 8,
    inset: CGFloat = 8
  ) -> WindowPreviewPanelPlacement {
    let visibleFrame = visibleFrame.standardized
    let preferredSide = preferredSide(
      dockFrame: dockFrame,
      visibleFrame: visibleFrame,
      orientation: orientation,
      dockedEdge: dockedEdge
    )
    let anchorRect = resolvedSourceRect(
      sourceRect,
      dockFrame: dockFrame,
      side: preferredSide
    )
    let placement = PanelPlacementGeometry(
      minimumUsableSize: minimumUsableSize,
      gap: gap,
      inset: inset
    ).placement(
      size: requestedSize,
      sourceRect: anchorRect,
      preferredSide: preferredSide,
      visibleFrame: visibleFrame
    )
    return WindowPreviewPanelPlacement(
      frame: placement.frame,
      side: placement.side
    )
  }

  private static func preferredSide(
    dockFrame: CGRect,
    visibleFrame: CGRect,
    orientation: Orientation,
    dockedEdge: DockScreenEdge?
  ) -> WindowPreviewPanelSide {
    if let dockedEdge {
      switch dockedEdge {
      case .bottom: return .above
      case .top: return .below
      case .left: return .right
      case .right: return .left
      }
    }
    return PanelPlacementGeometry.preferredSide(
      dockFrame: dockFrame,
      visibleFrame: visibleFrame,
      orientation: orientation
    )
  }

  private static func resolvedSourceRect(
    _ sourceRect: CGRect,
    dockFrame: CGRect,
    side: WindowPreviewPanelSide
  ) -> CGRect {
    let standardizedSource = sourceRect.standardized
    guard !standardizedSource.isEmpty,
      standardizedSource.origin.x.isFinite,
      standardizedSource.origin.y.isFinite,
      standardizedSource.width.isFinite,
      standardizedSource.height.isFinite
    else {
      let point: CGPoint
      switch side {
      case .above:
        point = CGPoint(x: dockFrame.midX, y: dockFrame.maxY)
      case .below:
        point = CGPoint(x: dockFrame.midX, y: dockFrame.minY)
      case .left:
        point = CGPoint(x: dockFrame.minX, y: dockFrame.midY)
      case .right:
        point = CGPoint(x: dockFrame.maxX, y: dockFrame.midY)
      }
      return CGRect(origin: point, size: .zero)
    }
    return standardizedSource
  }
}
