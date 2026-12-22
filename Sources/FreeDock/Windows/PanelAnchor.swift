import AppKit

/// Shared anchoring for the floating panels that open beside a dock: the rect
/// they grow from and the screen that rect sits on.
@MainActor
enum PanelAnchor {
  static let fallbackSize = CGSize(width: 48, height: 48)

  /// `sourceRect` when it is usable, otherwise a 48×48 square at the centre of
  /// `sourceDock`'s frame.
  static func rect(sourceRect: CGRect, sourceDock: DockPanel) -> CGRect {
    guard sourceRect.isEmpty else { return sourceRect }
    let dockFrame = sourceDock.frame
    return CGRect(
      x: dockFrame.midX - fallbackSize.width / 2,
      y: dockFrame.midY - fallbackSize.height / 2,
      width: fallbackSize.width,
      height: fallbackSize.height
    )
  }

  /// The screen whose frame contains `rect`'s centre, falling back to the
  /// dock's screen and then the main screen.
  static func screen(
    containing rect: CGRect,
    sourceDock: DockPanel
  ) -> NSScreen? {
    NSScreen.screens.first {
      $0.frame.contains(CGPoint(x: rect.midX, y: rect.midY))
    } ?? sourceDock.screen ?? NSScreen.main
  }
}
