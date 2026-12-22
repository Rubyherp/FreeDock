import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock preferences store")
struct DockPreferencesStoreTests {
  @Test("The store works with the default no-op actions")
  func defaultActionsAreNoOps() {
    let profile = DockProfile(name: "Default", docks: [DockConfig(name: "Default")])
    let store = DockPreferencesStore(profiles: [profile], activeProfileID: profile.id)

    store.refreshPermissions()
    store.refreshLaunchAtLogin()
    store.setLaunchAtLoginEnabled(true)
    store.openLoginItemsSettings()
    store.updateSelected(.iconSize(64))
    store.perform(.undo)
    store.resetGlobalShortcuts()

    #expect(store.selectedDock?.iconSize == 64)
    #expect(store.shortcutError == nil)
    #expect(store.launchAtLoginState.status == .enabled)
  }
}
