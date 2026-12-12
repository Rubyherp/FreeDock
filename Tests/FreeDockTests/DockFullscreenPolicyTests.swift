import CoreGraphics
import Foundation
import Testing

@testable import FreeDock

/// `hideInFullscreen` used to flip a window flag and nothing else. The policy is
/// deliberately narrow: only a frontmost window that spans the whole screen
/// counts. A screen whose `visibleFrame` equals its `frame` is *not* evidence —
/// a secondary display with no menu bar reports that on every ordinary space, so
/// that rule would hide the dock there permanently.
@Suite("Dock fullscreen policy")
struct DockFullscreenPolicyTests {
  private let screen = CGRect(x: 0, y: 0, width: 1_440, height: 900)

  @Test("Nothing hides while the setting is off")
  func settingOffNeverHides() {
    #expect(
      !DockFullscreenPolicy.shouldHide(
        hideInFullscreen: false,
        frontmostWindowCoversScreen: true
      )
    )
  }

  @Test("A frontmost window that spans the screen hides the dock")
  func coveringWindowHides() {
    #expect(
      DockFullscreenPolicy.shouldHide(
        hideInFullscreen: true,
        frontmostWindowCoversScreen: true
      )
    )
  }

  @Test("A normal window keeps the dock visible")
  func normalWindowKeepsDock() {
    #expect(
      !DockFullscreenPolicy.shouldHide(
        hideInFullscreen: true,
        frontmostWindowCoversScreen: false
      )
    )
  }

  @Test("A window that stops under the menu bar is not fullscreen")
  func windowBelowMenuBarIsNotFullscreen() {
    let underMenuBar = CGRect(x: 0, y: 0, width: 1_440, height: 875)

    #expect(!DockFullscreenPolicy.coversScreen(underMenuBar, screenFrame: screen))
  }

  @Test("Edge comparisons tolerate sub-point rounding")
  func edgeTolerance() {
    let almostFull = screen.insetBy(dx: 0.5, dy: 0.5)

    #expect(DockFullscreenPolicy.coversScreen(almostFull, screenFrame: screen))
  }

  @Test("Window-server frames flip into Cocoa coordinates")
  func windowServerFrameFlipping() {
    let flipped = DockFullscreenPolicy.cocoaFrame(
      fromWindowServerFrame: CGRect(x: 0, y: 0, width: 1_440, height: 900),
      primaryScreenHeight: 900
    )
    #expect(flipped == screen)

    let aboveTheMenuBar = DockFullscreenPolicy.cocoaFrame(
      fromWindowServerFrame: CGRect(x: 0, y: 25, width: 1_440, height: 875),
      primaryScreenHeight: 900
    )
    #expect(!DockFullscreenPolicy.coversScreen(aboveTheMenuBar, screenFrame: screen))
  }
}
