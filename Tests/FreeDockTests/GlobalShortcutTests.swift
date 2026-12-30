import AppKit
import Carbon.HIToolbox
import Foundation
import Testing

@testable import FreeDock

@Suite("Configurable global shortcuts")
struct GlobalShortcutTests {
  @Test("Default shortcuts preserve existing behavior")
  func defaults() {
    let settings = GlobalShortcutSettings()
    #expect(settings.showHideDocks.displayName == "⌃⌥Space")
    #expect(settings.quickLaunch.displayName == "⇧⌘Space")
    #expect(settings.validationError() == nil)
  }

  @Test("Shortcut settings round-trip in application config")
  func configRoundTrip() throws {
    let profile = DockProfile(name: "Work")
    var settings = GlobalShortcutSettings(
      showHideDocks: GlobalShortcut(
        keyCode: UInt32(kVK_ANSI_D),
        modifiers: UInt32(cmdKey) | UInt32(optionKey)
      ),
      quickLaunch: GlobalShortcut(
        keyCode: UInt32(kVK_ANSI_F),
        modifiers: UInt32(controlKey) | UInt32(shiftKey)
      )
    )
    settings.reconcileProfiles([profile])
    let config = AppConfig(profiles: [profile], globalShortcuts: settings)
    let decoded = try JSONDecoder().decode(
      AppConfig.self,
      from: JSONEncoder().encode(config)
    )
    #expect(decoded.globalShortcuts == settings)
  }

  @Test("Older configs receive default shortcuts")
  func legacyDefaults() throws {
    let data = Data(
      """
      { "formatVersion": 4, "docks": [] }
      """.utf8)
    let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
    #expect(decoded.globalShortcuts.showHideDocks == .defaultShowHide)
    #expect(decoded.globalShortcuts.quickLaunch == .defaultQuickLaunch)
    let defaultProfileShortcut = try #require(
      GlobalShortcutSettings.defaultProfileShortcuts.first)
    #expect(
      decoded.globalShortcuts.shortcut(
        forProfile: decoded.activeProfileID
      ) == defaultProfileShortcut)
  }

  @Test("Duplicate and modifierless shortcuts are rejected")
  func basicValidation() {
    let duplicate = GlobalShortcutSettings(
      showHideDocks: .defaultShowHide,
      quickLaunch: .defaultShowHide
    )
    #expect(duplicate.validationError()?.contains("same") == true)

    let modifierless = GlobalShortcut(
      keyCode: UInt32(kVK_ANSI_A),
      modifiers: 0
    )
    let invalid = GlobalShortcutSettings(
      showHideDocks: modifierless
    )
    #expect(invalid.validationError()?.contains("modifier") == true)
  }

  @Test("Profile shortcuts cannot collide with another global action")
  func profileCollision() {
    let profileID = UUID()
    let settings = GlobalShortcutSettings(
      profileShortcuts: [
        ProfileShortcutAssignment(
          profileID: profileID,
          shortcut: .defaultShowHide
        )
      ]
    )
    #expect(settings.validationError()?.contains("unique") == true)
  }

  @Test("Profile shortcuts follow profile identity and can stay cleared")
  func profileIdentityAndClearing() {
    let work = DockProfile(name: "Work")
    let personal = DockProfile(name: "Personal")
    var settings = GlobalShortcutSettings()
    settings.reconcileProfiles([work, personal])
    let workShortcut = settings.shortcut(forProfile: work.id)
    let personalShortcut = settings.shortcut(forProfile: personal.id)

    settings.reconcileProfiles([personal, work])
    #expect(settings.shortcut(forProfile: work.id) == workShortcut)
    #expect(settings.shortcut(forProfile: personal.id) == personalShortcut)

    settings.setProfileShortcut(nil, for: work.id)
    settings.reconcileProfiles([personal, work])
    #expect(settings.shortcut(forProfile: work.id) == nil)
  }

  @Test("New profiles receive the next unused default shortcut")
  func newProfileDefault() throws {
    let first = DockProfile(name: "First")
    let second = DockProfile(name: "Second")
    var settings = GlobalShortcutSettings()
    settings.reconcileProfiles([first])
    settings.reconcileProfiles([first, second])

    let firstDefault = try #require(
      GlobalShortcutSettings.defaultProfileShortcuts.first)
    #expect(
      settings.shortcut(forProfile: first.id)
        == firstDefault)
    #expect(
      settings.shortcut(forProfile: second.id)
        == GlobalShortcutSettings.defaultProfileShortcuts[1])
  }

  @Test("Every global action round-trips through one settings mapping")
  func actionRoundTrip() {
    var settings = GlobalShortcutSettings()
    for (index, action) in GlobalShortcutAction.allCases.enumerated() {
      let shortcut = GlobalShortcut(
        keyCode: GlobalShortcutManager.profileKeyCodes[
          index % GlobalShortcutManager.profileKeyCodes.count],
        modifiers: GlobalShortcutManager.standardModifiers
      )
      settings.set(shortcut, for: action)
      #expect(settings.shortcut(for: action) == shortcut)
    }
    #expect(
      settings.shortcut(for: .showHideDocks)
        != settings.shortcut(for: .quickLaunch)
    )
  }

  @Test("Encoded shortcut settings keep their on-disk key names")
  func encodedKeyNames() throws {
    let data = try JSONEncoder().encode(GlobalShortcutSettings())
    let object = try #require(
      try JSONSerialization.jsonObject(with: data) as? [String: Any]
    )
    #expect(Set(object.keys) == ["showHideDocks", "quickLaunch", "profileShortcuts"])
  }

  @Test("Shortcut bindings keep their key code and modifiers")
  func bindingFields() {
    let binding = ShortcutBinding(
      keyCode: UInt32(kVK_ANSI_K),
      modifiers: UInt32(cmdKey) | UInt32(shiftKey)
    )
    #expect(binding.keyCode == UInt32(kVK_ANSI_K))
    #expect(binding.modifiers == UInt32(cmdKey) | UInt32(shiftKey))
  }

  @Test("Shortcut registration identifiers are stable and disjoint")
  func registrationIdentifiers() {
    #expect(ShortcutRegistrationID.showHide == 1)
    #expect(ShortcutRegistrationID.quickLaunch == 100)
    #expect(ShortcutRegistrationID.profile(0) == 1_000)
    #expect(ShortcutRegistrationID.profile(5) == 1_005)
    #expect(
      Set([ShortcutRegistrationID.showHide, ShortcutRegistrationID.quickLaunch])
        .isDisjoint(with: [ShortcutRegistrationID.profile(0)])
    )
  }

  @Test("Carbon key codes map to the menu key equivalents AppKit expects")
  func menuKeyEquivalents() {
    func equivalent(_ keyCode: UInt32) -> String? {
      GlobalShortcut(keyCode: keyCode, modifiers: UInt32(cmdKey)).menuKeyEquivalent
    }

    #expect(equivalent(UInt32(kVK_ANSI_K)) == "k")
    #expect(equivalent(UInt32(kVK_ANSI_A)) == "a")
    #expect(equivalent(UInt32(kVK_ANSI_1)) == "1")
    #expect(equivalent(UInt32(kVK_Space)) == " ")
    #expect(equivalent(UInt32(kVK_Return)) == "\r")
    #expect(equivalent(UInt32(kVK_Tab)) == "\t")
    #expect(equivalent(UInt32(kVK_Delete)) == "\u{08}")
    #expect(equivalent(UInt32(kVK_ForwardDelete)) == "\u{F728}")
    #expect(equivalent(UInt32(kVK_Escape)) == "\u{1B}")
    #expect(equivalent(UInt32(kVK_LeftArrow)) == "←")
    #expect(equivalent(UInt32(kVK_DownArrow)) == "↓")
    #expect(equivalent(UInt32(kVK_PageDown)) == "\u{F72D}")
    #expect(equivalent(UInt32(kVK_F1)) == "\u{F704}")
    #expect(equivalent(UInt32(kVK_F12)) == "\u{F70F}")
    #expect(GlobalShortcut.menuKeyEquivalent(for: "F13") == nil)
    #expect(GlobalShortcut.menuKeyEquivalent(for: "Unknown") == nil)
  }

  @Test("Shortcut modifiers map to the menu modifier mask")
  func menuModifierMasks() {
    let all = GlobalShortcut(
      keyCode: UInt32(kVK_ANSI_K),
      modifiers: UInt32(cmdKey) | UInt32(optionKey) | UInt32(controlKey)
        | UInt32(shiftKey)
    )
    #expect(all.menuModifierFlags == [.command, .option, .control, .shift])
    let none = GlobalShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: 0)
    #expect(none.menuModifierFlags.isEmpty)
  }

  @Test("Re-applying a captured profile shortcut restores the original assignment")
  func capturedProfileShortcutRestoresAssignment() {
    var settings = GlobalShortcutSettings()
    let profileID = UUID()
    let saved = GlobalShortcut(
      keyCode: UInt32(kVK_ANSI_O),
      modifiers: UInt32(cmdKey) | UInt32(shiftKey)
    )
    settings.setProfileShortcut(saved, for: profileID)
    // Removing and re-adding the profile lets reconcile assign another default.
    settings.reconcileProfiles([])
    settings.reconcileProfiles([DockProfile(id: profileID, name: "Work")])

    let reassigned = settings.shortcut(forProfile: profileID)
    #expect(reassigned != saved)
    #expect(
      reassigned
        == GlobalShortcutSettings.defaultProfileShortcuts.first)

    var restored = settings
    restored.setProfileShortcut(saved, for: profileID)

    #expect(restored.shortcut(forProfile: profileID) == saved)
  }
}
