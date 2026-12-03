import AppKit
import SwiftUI

/// Reports pointer entry and exit for a SwiftUI view even when FreeDock is not
/// the active app.
///
/// SwiftUI's `onHover` only reports while the hosting window is key, so a
/// floating dock panel that never activates stays unresponsive until the user
/// clicks it. An `NSTrackingArea` marked `.activeAlways` keeps reporting in
/// inactive windows, which is what the system Dock does.
///
/// The view is hit-test transparent: it must never steal clicks from the
/// button it sits behind.
struct HoverTrackingArea: NSViewRepresentable {
  let onHoverChanged: (Bool) -> Void

  func makeNSView(context _: Context) -> TrackingView {
    let view = TrackingView()
    view.onHoverChanged = onHoverChanged
    return view
  }

  func updateNSView(_ nsView: TrackingView, context _: Context) {
    nsView.onHoverChanged = onHoverChanged
  }

  final class TrackingView: NSView {
    var onHoverChanged: ((Bool) -> Void)?
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
      if let hoverArea {
        removeTrackingArea(hoverArea)
      }
      let area = NSTrackingArea(
        rect: .zero,
        options: [
          .mouseEnteredAndExited,
          .activeAlways,
          .enabledDuringMouseDrag,
          .inVisibleRect,
        ],
        owner: self,
        userInfo: nil
      )
      addTrackingArea(area)
      hoverArea = area
      super.updateTrackingAreas()
    }

    override func mouseEntered(with _: NSEvent) {
      onHoverChanged?(true)
    }

    override func mouseExited(with _: NSEvent) {
      onHoverChanged?(false)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
  }
}
