import AppKit
import SwiftUI

@MainActor
final class TooltipManager {
  static let shared = TooltipManager()
  private var panel: NSPanel?
  private var showTask: DispatchWorkItem?
  private var hostingView: NSHostingView<AnyView>?

  func show(_ text: String, at screenRect: NSRect, orientation: Orientation) {
    showTask?.cancel()
    let task = DispatchWorkItem { [weak self] in
      self?.present(text, at: screenRect, orientation: orientation)
    }
    showTask = task
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: task)
  }

  func hide() {
    showTask?.cancel()
    showTask = nil
    panel?.orderOut(nil)
  }

  private func present(_ text: String, at screenRect: NSRect, orientation: Orientation) {
    let p =
      panel
      ?? NSPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
        defer: false)
    p.isOpaque = false
    p.backgroundColor = .clear
    p.level = .popUpMenu
    p.ignoresMouseEvents = true
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let content = AnyView(
      Text(text)
        .font(.system(size: 12, weight: .medium))
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 300)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 9, style: .continuous)
            .stroke(.white.opacity(0.25), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4))
    let host = hostingView ?? NSHostingView(rootView: content)
    host.rootView = content
    hostingView = host
    let size = host.fittingSize
    p.contentView = host
    let visible =
      (NSScreen.screens.max {
        $0.frame.intersection(screenRect).width * $0.frame.intersection(screenRect).height
          < $1.frame.intersection(screenRect).width * $1.frame.intersection(screenRect).height
      } ?? NSScreen.main)?.visibleFrame ?? screenRect.insetBy(dx: -300, dy: -100)
    var origin: NSPoint
    switch orientation {
    case .horizontal:
      origin = NSPoint(
        x: screenRect.midX - size.width / 2,
        y: screenRect.midY > visible.midY ? screenRect.minY - size.height - 6 : screenRect.maxY + 6)
    case .vertical:
      origin = NSPoint(
        x: screenRect.midX > visible.midX ? screenRect.minX - size.width - 6 : screenRect.maxX + 6,
        y: screenRect.midY - size.height / 2)
    }
    origin.x = max(visible.minX + 4, min(origin.x, visible.maxX - size.width - 4))
    origin.y = max(visible.minY + 4, min(origin.y, visible.maxY - size.height - 4))
    p.setFrame(NSRect(origin: origin, size: size), display: false)
    p.orderFront(nil)
    panel = p
  }
}
