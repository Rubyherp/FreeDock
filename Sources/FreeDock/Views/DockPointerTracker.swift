import AppKit
import SwiftUI

struct DockPointerTracker: NSViewRepresentable {
  let onMove: (CGPoint?) -> Void
  func makeNSView(context: Context) -> Tracker { Tracker() }
  func updateNSView(_ view: Tracker, context: Context) { view.onMove = onMove }
  final class Tracker: NSView {
    var onMove: (CGPoint?) -> Void = { _ in }
    private var area: NSTrackingArea?
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func updateTrackingAreas() {
      if let area { removeTrackingArea(area) }
      let area = NSTrackingArea(
        rect: bounds,
        options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
      addTrackingArea(area)
      self.area = area
      super.updateTrackingAreas()
    }
    override func mouseMoved(with event: NSEvent) { onMove(NSEvent.mouseLocation) }
    override func mouseEntered(with event: NSEvent) { onMove(NSEvent.mouseLocation) }
    override func mouseExited(with event: NSEvent) { onMove(nil) }
  }
}

enum DockMagnification {
  static func scale(distance: Double, iconSize: Double, peak: Double) -> Double {
    let radius = max(1, iconSize * 2.5)
    guard abs(distance) < radius else { return 1 }
    return 1 + (peak - 1) * (1 + cos(.pi * distance / radius)) / 2
  }
}
