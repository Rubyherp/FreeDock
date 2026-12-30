import AppKit
import Testing

@testable import FreeDock

@MainActor
@Suite("Panel dismiss monitor")
struct PanelDismissMonitorTests {
  @Test("Installs its monitors once and removes them idempotently")
  func installsAndRemovesMonitors() {
    _ = NSApplication.shared
    let monitor = PanelDismissMonitor()
    #expect(!monitor.isInstalled)

    monitor.install(
      localHandler: { event in event },
      globalHandler: {}
    )
    #expect(monitor.isInstalled)

    // A second install while installed must not stack another pair.
    monitor.install(
      localHandler: { _ in nil },
      globalHandler: {}
    )
    #expect(monitor.isInstalled)

    monitor.remove()
    #expect(!monitor.isInstalled)
    monitor.remove()
    #expect(!monitor.isInstalled)
  }

  @Test("Consumed keys stay suppressed while unhandled events pass through")
  func consumedKeys() throws {
    _ = NSApplication.shared
    let monitor = PanelDismissMonitor()
    let escape = try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
        windowNumber: 0, context: nil, characters: "\u{1b}",
        charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53
      )
    )
    monitor.install(localHandler: { _ in nil }, globalHandler: {})
    #expect(monitor.handleLocalEvent(escape) == nil)
    monitor.remove()
    #expect(monitor.handleLocalEvent(escape) === escape)
    monitor.install(localHandler: { $0 }, globalHandler: {})
    #expect(monitor.handleLocalEvent(escape) === escape)
    monitor.remove()
  }
}
