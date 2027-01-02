import AppKit
import SwiftUI

struct DockPointerTracker: NSViewRepresentable {
  var tracksMovement = true
  let onMove: (CGPoint?) -> Void
  func makeNSView(context: Context) -> Tracker {
    let view = Tracker()
    view.tracksMovement = tracksMovement
    return view
  }
  func updateNSView(_ view: Tracker, context: Context) { view.onMove = onMove }
  final class Tracker: NSView {
    var onMove: (CGPoint?) -> Void = { _ in }
    var tracksMovement = true
    private var area: NSTrackingArea?
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func updateTrackingAreas() {
      super.updateTrackingAreas()
      // AppKit resizes an inVisibleRect area automatically. Keep it across
      // layout passes so a stationary pointer retains its enter/exit pair.
      guard area == nil else { return }
      var options: NSTrackingArea.Options = [.mouseEnteredAndExited, .activeAlways, .inVisibleRect]
      if tracksMovement { options.insert(.mouseMoved) }
      let area = NSTrackingArea(
        rect: .zero, options: options, owner: self)
      addTrackingArea(area)
      self.area = area
    }
    override func mouseMoved(with event: NSEvent) { onMove(NSEvent.mouseLocation) }
    override func mouseEntered(with event: NSEvent) { onMove(NSEvent.mouseLocation) }
    override func mouseExited(with event: NSEvent) { onMove(nil) }
  }
}

extension View {
  /// Dock and preview panels normally stay non-key while another app has focus.
  func onPanelHover(_ action: @escaping (Bool) -> Void) -> some View {
    background(DockPointerTracker(tracksMovement: false) { action($0 != nil) })
  }
}

enum DockMagnification {
  static func scale(distance: Double, iconSize: Double, peak: Double) -> Double {
    let radius = max(1, iconSize * 2.5)
    guard abs(distance) < radius else { return 1 }
    return 1 + (peak - 1) * (1 + cos(.pi * distance / radius)) / 2
  }
}
