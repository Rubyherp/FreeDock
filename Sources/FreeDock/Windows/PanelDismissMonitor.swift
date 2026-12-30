import AppKit

/// The pair of local and global event monitors a floating panel installs
/// while it is visible: a click outside the panel (and its source) dismisses
/// it, and a local key event may be swallowed by the panel.
///
/// The helper owns the monitor tokens so a controller that is released without
/// calling `remove()` still uninstalls them from `deinit` (the 2.7 guarantee).
@MainActor
final class PanelDismissMonitor {
  private static let localEvents: NSEvent.EventTypeMask = [
    .keyDown, .leftMouseDown, .rightMouseDown,
  ]
  private static let globalEvents: NSEvent.EventTypeMask = [
    .leftMouseDown, .rightMouseDown,
  ]

  // `nonisolated(unsafe)` only so `deinit` can uninstall the monitors this
  // object owns; every other access stays on the main actor.
  nonisolated(unsafe) private var localEventMonitor: Any?
  nonisolated(unsafe) private var globalEventMonitor: Any?
  private var localHandler: (@MainActor (NSEvent) -> NSEvent?)?
  private var globalHandler: (@MainActor () -> Void)?

  var isInstalled: Bool {
    localEventMonitor != nil || globalEventMonitor != nil
  }

  /// Installs the monitors unless they are already installed. `localHandler`
  /// returns the event to pass it on, or `nil` to swallow it; `globalHandler`
  /// runs on the main actor after a global mouse-down.
  func install(
    localHandler: @escaping @MainActor (NSEvent) -> NSEvent?,
    globalHandler: @escaping @MainActor () -> Void
  ) {
    guard localEventMonitor == nil,
      globalEventMonitor == nil
    else {
      return
    }
    self.localHandler = localHandler
    self.globalHandler = globalHandler
    localEventMonitor = NSEvent.addLocalMonitorForEvents(
      matching: Self.localEvents
    ) { [weak self] event in
      guard let self else { return event }
      return self.handleLocalEvent(event)
    }
    globalEventMonitor = NSEvent.addGlobalMonitorForEvents(
      matching: Self.globalEvents
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.globalHandler?()
      }
    }
  }

  func handleLocalEvent(_ event: NSEvent) -> NSEvent? {
    guard let localHandler else { return event }
    // A nil result means the panel consumed the event.
    return localHandler(event)
  }

  func remove() {
    localHandler = nil
    globalHandler = nil
    if let localEventMonitor {
      NSEvent.removeMonitor(localEventMonitor)
      self.localEventMonitor = nil
    }
    if let globalEventMonitor {
      NSEvent.removeMonitor(globalEventMonitor)
      self.globalEventMonitor = nil
    }
  }

  deinit {
    if let localEventMonitor { NSEvent.removeMonitor(localEventMonitor) }
    if let globalEventMonitor { NSEvent.removeMonitor(globalEventMonitor) }
  }
}
