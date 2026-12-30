import Cocoa
import SwiftUI
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock panel")
struct DockPanelTests {
  @Test("Dock panel accepts key focus only during Quick Launch")
  func dockPanelScopesKeyFocusToQuickLaunch() {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(),
      contentRect: NSRect(x: 0, y: 0, width: 240, height: 80)
    )
    defer { panel.tearDown() }

    #expect(!panel.canBecomeKey)
    #expect(!panel.isMovableByWindowBackground)

    panel.setQuickLaunchKeyMode(true)
    #expect(panel.canBecomeKey)
    var requestedClose = false
    panel.onQuickLaunchClose = { requestedClose = true }
    let closeItem = NSMenuItem(
      title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    #expect(panel.validateMenuItem(closeItem))
    panel.performClose(nil)
    #expect(requestedClose)

    panel.setQuickLaunchKeyMode(false)
    #expect(!panel.canBecomeKey)

    panel.setPositionLocked(false)
    #expect(!panel.isPositionLocked)
    #expect(!panel.isMovableByWindowBackground)

    panel.setPositionLocked(true)
    #expect(panel.isPositionLocked)
    #expect(!panel.isMovableByWindowBackground)

    panel.setContentView(EmptyView())
    #expect(panel.contentView?.mouseDownCanMoveWindow == false)
    #expect(panel.contentView?.subviews.first?.mouseDownCanMoveWindow == false)
    #expect(panel.contentView?.subviews.first?.acceptsFirstMouse(for: nil) == true)
  }

  @Test("Position lock disables move and resize handles")
  func dockPositionLockDisablesHandles() {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(),
      contentRect: NSRect(x: 0, y: 0, width: 240, height: 80)
    )
    defer { panel.tearDown() }

    let dragHandle = DockDragHandleView(
      frame: NSRect(x: 0, y: 0, width: 20, height: 60)
    )
    dragHandle.dockPanel = panel
    let resizeHandle = DockResizeHandleView(
      frame: NSRect(x: 0, y: 0, width: 20, height: 60)
    )
    resizeHandle.dockPanel = panel
    let point = NSPoint(x: 10, y: 30)

    panel.setPositionLocked(false)
    #expect(dragHandle.hitTest(point) === dragHandle)
    #expect(resizeHandle.hitTest(point) === resizeHandle)

    panel.setPositionLocked(true)
    #expect(dragHandle.hitTest(point) == nil)
    #expect(resizeHandle.hitTest(point) == nil)
  }

  @Test("Hidden dock reveal tracking remains active during Finder drags")
  func hiddenDockRevealTrackingSupportsExternalDrags() throws {
    _ = NSApplication.shared
    let container = DockContainerView(
      frame: NSRect(x: 0, y: 0, width: 240, height: 80)
    )
    container.updateTrackingAreas()

    let trackingArea = try #require(
      container.trackingAreas.first {
        $0.owner === container
      }
    )
    let options = trackingArea.options
    #expect(options.contains(.mouseEnteredAndExited))
    #expect(options.contains(.activeAlways))
    #expect(options.contains(.enabledDuringMouseDrag))
    #expect(options.contains(.inVisibleRect))
  }

  @Test("Panel anchors fall back to a 48-point square at the dock centre")
  func panelAnchorFallsBackToDockCentre() {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(),
      contentRect: NSRect(x: 100, y: 200, width: 200, height: 60)
    )
    defer { panel.tearDown() }
    let sourceRect = NSRect(x: 150, y: 210, width: 20, height: 20)
    let anchor = PanelAnchor.rect(
      sourceRect: .zero,
      sourceDock: panel
    )

    #expect(anchor.size == CGSize(width: 48, height: 48))
    #expect(anchor.midX == panel.frame.midX)
    #expect(anchor.midY == panel.frame.midY)
    #expect(PanelAnchor.rect(sourceRect: sourceRect, sourceDock: panel) == sourceRect)
  }
}
