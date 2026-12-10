import Cocoa
import Testing

@testable import FreeDock

/// The three fixes behind this suite: a scale-aware thumbnail budget, pointer
/// tracking that only runs when something consumes the pointer, and rect reports
/// that coalesce instead of queueing one main-queue hop per cell.
@MainActor
@Suite("Preview stalls", .serialized)
struct PreviewStallsTests {
  private func drainMainQueue() async {
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      DispatchQueue.main.async { continuation.resume() }
    }
  }

  @Test("Thumbnail pixel budget honours the backing scale")
  func pixelSizeHonoursScale() {
    let source = CGSize(width: 800, height: 600)
    let budget = CGSize(width: 166, height: 96)

    let at1x = DockWindowThumbnailGeometry.pixelSize(for: source, fitting: budget, scale: 1)
    let at2x = DockWindowThumbnailGeometry.pixelSize(for: source, fitting: budget, scale: 2)

    #expect(at1x == CGSize(width: 128, height: 96))
    #expect(at2x == CGSize(width: 256, height: 192))
  }

  @Test("A defaulted scale reproduces the old 1x behaviour")
  func defaultScaleIsOne() {
    let source = CGSize(width: 400, height: 200)
    let budget = CGSize(width: 100, height: 100)

    #expect(
      DockWindowThumbnailGeometry.pixelSize(for: source, fitting: budget)
        == DockWindowThumbnailGeometry.pixelSize(for: source, fitting: budget, scale: 1))
  }

  @Test("A non-positive scale yields no capture")
  func zeroScaleIsRejected() {
    #expect(
      DockWindowThumbnailGeometry.pixelSize(
        for: CGSize(width: 100, height: 100), fitting: CGSize(width: 50, height: 50), scale: 0)
        == .zero)
  }

  @Test("Pointer tracking is only on when something reads the pointer")
  func pointerTrackingPredicate() {
    #expect(
      !DockContentView.tracksPointer(magnificationEnabled: false, quickLaunchPresented: false))
    #expect(
      DockContentView.tracksPointer(magnificationEnabled: true, quickLaunchPresented: false))
    #expect(
      DockContentView.tracksPointer(magnificationEnabled: false, quickLaunchPresented: true))
  }

  @Test("A burst of rect requests produces one report")
  func rectReportsCoalesce() async throws {
    _ = NSApplication.shared
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 120, height: 120),
      styleMask: [.borderless], backing: .buffered, defer: false)
    // Programmatic windows default to releasing themselves on close, which
    // over-releases under ARC and traps when a second window is made.
    window.isReleasedWhenClosed = false
    defer { window.close() }

    let probe = ScreenRectReader.ProbeView(frame: NSRect(x: 10, y: 10, width: 20, height: 20))
    var reported: [NSRect] = []
    probe.onRect = { reported.append($0) }
    window.contentView?.addSubview(probe)

    for _ in 0..<50 {
      probe.requestReport()
    }
    await drainMainQueue()

    #expect(reported.count == 1)

    probe.requestReport()
    await drainMainQueue()

    #expect(reported.count == 1)
  }

  @Test("Moving the view produces a new report")
  func movedViewReportsAgain() async throws {
    _ = NSApplication.shared
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
      styleMask: [.borderless], backing: .buffered, defer: false)
    // Programmatic windows default to releasing themselves on close, which
    // over-releases under ARC and traps when a second window is made.
    window.isReleasedWhenClosed = false
    defer { window.close() }

    let probe = ScreenRectReader.ProbeView(frame: NSRect(x: 0, y: 0, width: 20, height: 20))
    var reported: [NSRect] = []
    probe.onRect = { reported.append($0) }
    window.contentView?.addSubview(probe)

    probe.requestReport()
    await drainMainQueue()
    probe.frame.origin.x = 60
    probe.requestReport()
    await drainMainQueue()

    #expect(reported.count == 2)
    #expect(reported.last?.midX != reported.first?.midX)
  }
}
