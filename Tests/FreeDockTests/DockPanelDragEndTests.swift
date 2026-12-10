import Cocoa
import Testing

@testable import FreeDock

/// Minimal `NSDraggingInfo` so the panel's drag-destination methods can be
/// driven the way AppKit drives them, without a real drag session.
private final class DragInfoStub: NSObject, NSDraggingInfo {
  private let pasteboard: NSPasteboard

  init(urls: [URL]) {
    pasteboard = NSPasteboard(name: NSPasteboard.Name("fd-drag-\(UUID().uuidString)"))
    pasteboard.clearContents()
    pasteboard.writeObjects(urls.map { $0 as NSURL })
  }

  var draggingDestinationWindow: NSWindow? { nil }
  var draggingSourceOperationMask: NSDragOperation { .copy }
  var draggingLocation: NSPoint { .zero }
  var draggedImageLocation: NSPoint { .zero }
  var draggedImage: NSImage? { nil }
  var draggingPasteboard: NSPasteboard { pasteboard }
  var draggingSource: Any? { nil }
  var draggingSequenceNumber: Int { 1 }
  var draggingFormation: NSDraggingFormation = .default
  var animatesToDestination: Bool = false
  var numberOfValidItemsForDrop: Int = 1
  var springLoadingHighlight: NSSpringLoadingHighlight { .none }
  func slideDraggedImage(to screenPoint: NSPoint) {}
  func resetSpringLoading() {}
  func enumerateDraggingItems(
    options: NSDraggingItemEnumerationOptions,
    for view: NSView?,
    classes: [AnyClass],
    searchOptions: [NSPasteboard.ReadingOptionKey: Any],
    using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
  ) {}
}

/// A cancelled drag reaches `draggingEnded(_:)` but never `draggingExited(_:)`;
/// the panel must still hand the dock a reset so it stops suspending hover.
@MainActor
@Suite("Dock panel drag end")
struct DockPanelDragEndTests {
  private func makePanel() -> DockPanel {
    _ = NSApplication.shared
    return DockPanel(
      dockID: UUID(), contentRect: NSRect(x: 0, y: 0, width: 240, height: 80))
  }

  @Test("A cancelled drag ends panel targeting without draggingExited")
  func draggingEndedClearsTargeting() {
    let panel = makePanel()
    defer { panel.tearDown() }
    panel.panelFileDropHandler = { _ in true }

    var targeting: [Bool] = []
    var sessionsEnded = 0
    panel.externalFileDropTargetingChanged = { targeting.append($0) }
    panel.fileDragSessionEnded = { sessionsEnded += 1 }

    let info = DragInfoStub(urls: [URL(fileURLWithPath: "/Applications/One.app")])
    _ = panel.draggingEntered(info)
    #expect(targeting == [true])

    panel.draggingEnded(info)

    #expect(targeting == [true, false])
    #expect(sessionsEnded == 1)
  }

  @Test("Exit followed by end leaves the panel untargeted")
  func exitThenEndLeavesTargetingOff() {
    let panel = makePanel()
    defer { panel.tearDown() }
    panel.panelFileDropHandler = { _ in true }

    var targeting: [Bool] = []
    panel.externalFileDropTargetingChanged = { targeting.append($0) }
    panel.fileDragSessionEnded = {}

    let info = DragInfoStub(urls: [URL(fileURLWithPath: "/Applications/One.app")])
    _ = panel.draggingEntered(info)
    panel.draggingExited(info)
    panel.draggingEnded(info)

    #expect(targeting == [true, false, false])
  }

  @Test("A drag with no file URLs never reports targeting")
  func emptyDragDoesNotTarget() {
    let panel = makePanel()
    defer { panel.tearDown() }
    panel.panelFileDropHandler = { _ in true }

    var targeting: [Bool] = []
    panel.externalFileDropTargetingChanged = { targeting.append($0) }
    panel.fileDragSessionEnded = {}

    let info = DragInfoStub(urls: [])
    _ = panel.draggingEntered(info)
    panel.draggingEnded(info)

    #expect(!targeting.contains(true))
  }
}
