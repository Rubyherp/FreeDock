import Foundation

typealias FolderStackPanelSide = PanelPlacementSide

struct FolderStackPanelPlacement: Equatable, Sendable {
  let frame: CGRect
  let side: FolderStackPanelSide
}

enum FolderStackPanelGeometry {
  private static let minimumUsableSize = CGSize(
    width: 260,
    height: 180
  )

  static func placement(
    size: CGSize,
    sourceRect: CGRect,
    dockFrame: CGRect,
    visibleFrame: CGRect,
    orientation: Orientation,
    gap: CGFloat = 10,
    inset: CGFloat = 12
  ) -> FolderStackPanelPlacement {
    let placement = PanelPlacementGeometry(
      minimumUsableSize: minimumUsableSize,
      gap: gap,
      inset: inset
    ).placement(
      size: size,
      sourceRect: sourceRect,
      preferredSide: PanelPlacementGeometry.preferredSide(
        dockFrame: dockFrame,
        visibleFrame: visibleFrame,
        orientation: orientation
      ),
      visibleFrame: visibleFrame
    )
    return FolderStackPanelPlacement(
      frame: placement.frame,
      side: placement.side
    )
  }
}
