import Cocoa
import Testing

@testable import FreeDock

/// `dockPanelDidMove` snaps with `setFrame(..., animate: true)` and then, in the
/// same run-loop turn, asks the panel to work out its auto-hide edge. `frame` at
/// that moment is still the frame the panel is animating away from, so a dock
/// released a few points off an edge measured as "not on the edge" and stopped
/// auto-hiding — and `frameForPersistence` stored the pre-move origin.
///
/// This test pins the fix's contract: the caller may supply the frame the panel
/// will rest at, and persistence follows that frame, not the live one.
@MainActor
@Suite("Auto-hide resting frame")
struct AutoHideRestingFrameTests {
  private func makePanel() -> DockPanel {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(), contentRect: NSRect(x: 0, y: 0, width: 240, height: 80))
    panel.isReleasedWhenClosed = false
    panel.autoHideWhenDocked = true
    return panel
  }

  @Test("A resting frame that is on an edge wins over the live animated frame")
  func restingFrameDecidesTheEdge() throws {
    let screen = try #require(NSScreen.main)
    let visible = screen.visibleFrame
    let panel = makePanel()
    defer { panel.tearDown() }

    // Parked 40 pt off the left edge: the live frame is not docked.
    let resting = NSRect(
      x: visible.minX + 40, y: visible.midY - 40, width: 240, height: 80)
    panel.setFrame(resting, display: false)
    panel.updateAutoHideEdge()
    #expect(panel.dockedEdgeForLayout == nil)

    // The snap target is flush with the left edge. The edge pass must use it,
    // even though `frame` still reports the resting position here.
    let snapped = NSRect(x: visible.minX, y: resting.minY, width: 240, height: 80)
    panel.updateAutoHideEdge(restingFrame: snapped)

    #expect(panel.dockedEdgeForLayout == .left)
    #expect(panel.frameForPersistence == snapped)
  }

  @Test("Without a resting frame the live frame is still measured")
  func liveFrameStillMeasured() throws {
    let screen = try #require(NSScreen.main)
    let visible = screen.visibleFrame
    let panel = makePanel()
    defer { panel.tearDown() }

    let flush = NSRect(x: visible.minX, y: visible.midY - 40, width: 240, height: 80)
    panel.setFrame(flush, display: false)
    panel.updateAutoHideEdge()

    #expect(panel.dockedEdgeForLayout == .left)
  }
}
