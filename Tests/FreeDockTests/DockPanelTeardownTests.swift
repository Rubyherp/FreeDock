import Cocoa
import Testing

@testable import FreeDock

/// `DockContentView` installs escaping closures on the panel that mutate its
/// `@State`; the view owns the panel, so unless `tearDown()` nils them the pair
/// never deallocates and `closeAllDockPanels()` leaks one panel per rebuild.
@MainActor
@Suite("Dock panel teardown")
struct DockPanelTeardownTests {
  @Test("tearDown releases the view-capturing closures")
  func tearDownReleasesViewClosures() {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(), contentRect: NSRect(x: 0, y: 0, width: 240, height: 80))

    panel.externalFileDropTargetingChanged = { _ in }
    panel.fileDragSessionEnded = {}
    panel.panelFileDropHandler = { _ in true }

    panel.tearDown()

    #expect(panel.externalFileDropTargetingChanged == nil)
    #expect(panel.fileDragSessionEnded == nil)
    #expect(panel.panelFileDropHandler == nil)
  }

  @Test("tearDown is idempotent")
  func tearDownTwiceIsSafe() {
    _ = NSApplication.shared
    let panel = DockPanel(
      dockID: UUID(), contentRect: NSRect(x: 0, y: 0, width: 240, height: 80))

    panel.tearDown()
    panel.tearDown()

    #expect(panel.externalFileDropTargetingChanged == nil)
    #expect(panel.fileDragSessionEnded == nil)
  }
}
