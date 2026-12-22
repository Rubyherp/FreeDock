import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock preferences store")
struct DockPreferencesStoreTests {
  @Test("The active profile is read through one accessor")
  func activeProfileAccessor() {
    let work = DockProfile(name: "Work", docks: [DockConfig(name: "Work Dock")])
    let personal = DockProfile(name: "Personal", docks: [DockConfig(name: "Personal Dock")])
    let store = DockPreferencesStore(profiles: [work, personal], activeProfileID: work.id)

    #expect(store.activeProfile == work)
    #expect(store.activeProfileName == "Work")

    store.reload(profiles: [work, personal], activeProfileID: personal.id)

    #expect(store.activeProfile == personal)
    #expect(store.activeProfileName == "Personal")
    #expect(store.docks.map(\.name) == ["Personal Dock"])

    let orphan = DockPreferencesStore(profiles: [work], activeProfileID: UUID())
    #expect(orphan.activeProfile == nil)
    #expect(orphan.activeProfileName == "Default")
    #expect(orphan.activeProfileAutomationRules.isEmpty)
  }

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
