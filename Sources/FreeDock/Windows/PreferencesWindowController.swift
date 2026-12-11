import Cocoa
import SwiftUI

@MainActor
final class PreferencesWindowController: NSWindowController, NSWindowDelegate {
  private let store: DockPreferencesStore
  private var permissionRefreshTimer: Timer?
  private var activationObserver: (any NSObjectProtocol)?

  /// Grants only change while the user is inside System Settings, so regaining
  /// focus is the moment the pane can go stale. The poll stays as a backstop for
  /// the layouts that never deliver an activation change — Split View, a window
  /// on another Space, or a pane restored by the Dock — at a rate that costs a
  /// TCC preflight only every couple of seconds instead of every 0.9 s.
  private static let safetyNetInterval: TimeInterval = 2.5

  init(store: DockPreferencesStore) {
    self.store = store
    let window = PreferencesWindow(
      contentRect: NSRect(x: 0, y: 0, width: 940, height: 740),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.title = "FreeDock Settings"
    window.titlebarAppearsTransparent = true
    window.minSize = NSSize(width: 820, height: 640)
    window.isReleasedWhenClosed = false
    window.contentViewController = NSHostingController(
      rootView: DockPreferencesView(store: store)
    )
    window.center()
    window.setFrameAutosaveName("FreeDockPreferencesWindow")
    super.init(window: window)
    window.delegate = self
    window.onFind = {
      NotificationCenter.default.post(
        name: .freeDockFocusSettingsSearch,
        object: nil
      )
    }
  }

  @available(*, unavailable)
  required init?(coder _: NSCoder) {
    fatalError("init(coder:) is unavailable")
  }

  func show() {
    NSApp.activate(ignoringOtherApps: true)
    showWindow(nil)
    window?.deminiaturize(nil)
    window?.makeKeyAndOrderFront(nil)
    store.refreshPermissions()
    startPermissionRefresh()
  }

  func windowWillClose(_: Notification) {
    stopPermissionRefresh()
  }

  func windowDidMiniaturize(_: Notification) {
    stopPermissionRefresh()
  }

  func windowDidDeminiaturize(_: Notification) {
    store.refreshPermissions()
    startPermissionRefresh()
  }

  private func startPermissionRefresh() {
    guard
      window?.isVisible == true,
      window?.isMiniaturized == false
    else {
      return
    }

    startPermissionRefreshTimer()
    startPermissionActivationRefresh()
  }

  private func stopPermissionRefresh() {
    stopPermissionRefreshTimer()
    stopPermissionActivationRefresh()
  }

  private func startPermissionRefreshTimer() {
    guard permissionRefreshTimer == nil else { return }

    let timer = Timer(
      timeInterval: Self.safetyNetInterval,
      target: self,
      selector: #selector(refreshPermissionStatus),
      userInfo: nil,
      repeats: true
    )
    timer.tolerance = 0.5
    RunLoop.main.add(timer, forMode: .common)
    permissionRefreshTimer = timer
  }

  private func stopPermissionRefreshTimer() {
    permissionRefreshTimer?.invalidate()
    permissionRefreshTimer = nil
  }

  /// A grant is made in System Settings, so FreeDock is inactive for the whole
  /// time it could happen; coming back to the front is the one event that always
  /// means "re-read TCC now".
  private func startPermissionActivationRefresh() {
    guard activationObserver == nil else { return }

    activationObserver = NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification,
      object: NSApplication.shared,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        self?.refreshPermissionStatus()
      }
    }
  }

  private func stopPermissionActivationRefresh() {
    guard let activationObserver else { return }
    NotificationCenter.default.removeObserver(activationObserver)
    self.activationObserver = nil
  }

  @objc private func refreshPermissionStatus() {
    store.refreshPermissions()
  }

}

private final class PreferencesWindow: NSWindow {
  var onFind: (() -> Void)?

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    let modifiers = event.modifierFlags.intersection(
      .deviceIndependentFlagsMask
    )
    if modifiers == .command,
      event.charactersIgnoringModifiers?.lowercased() == "f"
    {
      onFind?()
      return true
    }
    return super.performKeyEquivalent(with: event)
  }
}
