import AppKit
import SwiftUI

/// Reports a SwiftUI view's rect in screen coordinates.
///
/// This runs on every SwiftUI update of the view it is attached to — and while
/// the pointer moves, that is once per pointer sample per dock item. The rect is
/// therefore read synchronously and published to SwiftUI only when it actually
/// changed; the previous unconditional `DispatchQueue.main.async` queued one
/// block per item per sample, whether or not anything had moved.
struct ScreenRectReader: NSViewRepresentable {
  let onRect: (NSRect) -> Void

  func makeNSView(context _: Context) -> ReaderView {
    let view = ReaderView()
    view.onRect = onRect
    return view
  }

  func updateNSView(_ view: ReaderView, context _: Context) {
    view.onRect = onRect
    view.publishIfNeeded()
  }

  final class ReaderView: NSView {
    var onRect: (NSRect) -> Void = { _ in }
    private var lastRect: NSRect?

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
      publishIfNeeded()
    }

    deinit {
      NotificationCenter.default.removeObserver(self)
    }

    @objc private func windowDidMove() {
      publishIfNeeded()
    }

    func publishIfNeeded() {
      guard let window else { return }
      let rect = window.convertToScreen(convert(bounds, to: nil))
      guard rect != lastRect else { return }
      lastRect = rect
      // Publish after layout settles, and drop the publish if the rect moved on
      // again in the meantime.
      DispatchQueue.main.async { [weak self] in
        guard let self, rect == self.lastRect else { return }
        self.onRect(rect)
      }
    }
  }
}
