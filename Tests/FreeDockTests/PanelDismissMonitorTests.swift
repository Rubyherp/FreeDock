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
}
