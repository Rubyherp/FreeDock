import Carbon.HIToolbox
import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock preferences store")
struct DockPreferencesStoreTests {
  @Test("Shortcut edits commit only after validation and owner acceptance")
  func shortcutCommitPath() {
    let profiles = [
      DockProfile(name: "Work"),
      DockProfile(name: "Personal"),
    ]
    var accepted: [GlobalShortcutSettings] = []
    var rejection: String?
    let store = DockPreferencesStore(
      profiles: profiles,
      activeProfileID: profiles[0].id,
      actions: DockPreferencesActions(
        onGlobalShortcutsChange: { candidate in
          accepted.append(candidate)
          return rejection
        }
      )
    )
    let initial = store.globalShortcuts
    let valid = GlobalShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(cmdKey))
    let invalid = GlobalShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: 0)
    let alternative = GlobalShortcut(
      keyCode: UInt32(kVK_ANSI_J),
      modifiers: UInt32(cmdKey)
    )

    store.updateGlobalShortcut(invalid, for: .quickLaunch)
    #expect(store.shortcutError != nil)
    #expect(store.globalShortcuts == initial)
    #expect(accepted.isEmpty)

    store.updateGlobalShortcut(valid, for: .quickLaunch)
    #expect(store.shortcutError == nil)
    #expect(store.globalShortcuts.quickLaunch == valid)
    #expect(accepted.count == 1)

    rejection = "Registration refused"
    store.updateGlobalShortcut(alternative, for: .quickLaunch)
    #expect(store.shortcutError == "Registration refused")
    #expect(store.globalShortcuts.quickLaunch == valid)
    #expect(accepted.count == 2)

    rejection = nil
    let profileShortcut = GlobalShortcut(
      keyCode: UInt32(kVK_ANSI_P),
      modifiers: UInt32(controlKey) | UInt32(optionKey)
    )
    store.updateProfileShortcut(profileShortcut, for: profiles[1].id)
    #expect(store.shortcutError == nil)
    #expect(store.globalShortcuts.shortcut(forProfile: profiles[1].id) == profileShortcut)
    #expect(accepted.count == 3)

    store.resetGlobalShortcuts()
    var expectedDefaults = GlobalShortcutSettings()
    expectedDefaults.reconcileProfiles(profiles)
    #expect(store.shortcutError == nil)
    #expect(store.globalShortcuts == expectedDefaults)
    #expect(accepted.count == 4)
  }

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
