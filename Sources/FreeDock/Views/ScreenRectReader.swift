import AppKit
import SwiftUI

/// Reads a SwiftUI view's screen rect via AppKit, and keeps the dock's published
/// geometry honest without making the pointer pay for it.
///
/// Every item cell installs one of these, and layout changes arrive in bursts. A
/// plain `DispatchQueue.main.async` per update queues one hop per cell per burst,
/// so requests are coalesced: at most one hop is ever outstanding, it publishes
/// the newest rect, and it stays silent when the rect is unchanged. The window
/// move observer covers the move that no layout pass announces — dragging the
/// panel — since without it every cell would keep reporting its pre-drag rect.
struct ScreenRectReader: NSViewRepresentable {
  let onRect: (NSRect) -> Void

  func makeNSView(context _: Context) -> ProbeView {
    ProbeView()
  }

  /// The hop is kept because layout may not have settled yet; `onRect` is not
  /// called from inside the view update.
  func updateNSView(_ nsView: ProbeView, context _: Context) {
    nsView.onRect = onRect
    nsView.requestReport()
  }

  final class ProbeView: NSView {
    var onRect: ((NSRect) -> Void)?

    /// Set while a main-queue hop is outstanding. Later requests are superseded
    /// rather than queued, because the hop reads the bounds when it runs.
    private var isReportQueued = false
    /// A report was wanted but the view had no window. It is held until the view
    /// lands in a window instead of being dropped forever.
    private var isReportDeferred = false
    private var lastReportedRect: NSRect?

    func requestReport() {
      guard !isReportQueued else { return }
      isReportQueued = true
      DispatchQueue.main.async { [weak self] in
        self?.report()
      }
    }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(
        self,
        name: NSWindow.didMoveNotification,
        object: nil
      )
      if let window {
        NotificationCenter.default.addObserver(
          self,
          selector: #selector(windowDidMove),
          name: NSWindow.didMoveNotification,
          object: window
        )
      }
      guard window != nil, isReportDeferred else { return }
      isReportDeferred = false
      requestReport()
    }

    deinit {
      NotificationCenter.default.removeObserver(self)
    }

    @objc private func windowDidMove() {
      requestReport()
    }

    private func report() {
      isReportQueued = false
      guard let window else {
        // No window yet: retry when `viewDidMoveToWindow` fires, so the rect is
        // not lost even if no further update arrives.
        isReportDeferred = true
        return
      }
      let rect = window.convertToScreen(convert(bounds, to: nil))
      guard rect != lastReportedRect else { return }
      lastReportedRect = rect
      onRect?(rect)
    }
  }
}
