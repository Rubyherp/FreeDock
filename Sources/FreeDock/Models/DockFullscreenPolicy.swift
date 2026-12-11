import CoreGraphics
import Foundation

/// Decides whether a dock should step aside for a fullscreen space.
///
/// macOS exposes no public "is this space fullscreen" query, so the decision is
/// a heuristic: the frontmost application owns a window that covers the dock's
/// whole screen. A fullscreen app is frontmost on the space it owns and its
/// window spans the display, unlike a normal window that stops below the menu
/// bar or above the Dock.
///
/// Deliberately *not* used: a screen whose `visibleFrame` equals its `frame`.
/// That looks like "menu bar and Dock are both hidden", but a secondary display
/// with no menu bar reports it on every ordinary space too, so the rule would
/// hide the dock there permanently once `hideInFullscreen` is on.
///
/// Known limit: an app that fullscreens into a window smaller than the display
/// (some games) is not recognised. Erring that way is the safe direction — the
/// dock stays visible rather than disappearing with no way back.
enum DockFullscreenPolicy {
  /// Fullscreen windows are sized to the display, so a one-point tolerance
  /// absorbs the rounding between window-server frames and a screen's
  /// backing-scaled geometry.
  private static let tolerance: CGFloat = 1

  static func shouldHide(
    hideInFullscreen: Bool,
    frontmostWindowCoversScreen: Bool
  ) -> Bool {
    hideInFullscreen && frontmostWindowCoversScreen
  }

  /// True when `frame` spans the whole screen, ignoring sub-point rounding. All
  /// four edges have to agree: a window that fills the width but stops under
  /// the menu bar is not fullscreen.
  static func coversScreen(_ frame: CGRect, screenFrame: CGRect) -> Bool {
    guard !screenFrame.isEmpty else { return false }
    return abs(frame.minX - screenFrame.minX) <= tolerance
      && abs(frame.minY - screenFrame.minY) <= tolerance
      && abs(frame.maxX - screenFrame.maxX) <= tolerance
      && abs(frame.maxY - screenFrame.maxY) <= tolerance
  }

  /// Converts a window-server frame — top-left origin, y growing down, relative
  /// to the primary display — into Cocoa screen coordinates, bottom-left origin,
  /// y growing up, so it can be compared with `NSScreen.frame`.
  static func cocoaFrame(
    fromWindowServerFrame frame: CGRect,
    primaryScreenHeight: CGFloat
  ) -> CGRect {
    CGRect(
      x: frame.minX,
      y: primaryScreenHeight - frame.maxY,
      width: frame.width,
      height: frame.height
    )
  }
}
