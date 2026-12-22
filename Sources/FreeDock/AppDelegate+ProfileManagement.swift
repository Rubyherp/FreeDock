import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  @objc func createProfile() {
    guard
      let name = promptForProfileName(
        title: "New Profile",
        message: "Create a separate set of docks for a workflow.",
        initialValue: suggestedProfileName()
      )
    else { return }

    saveAllPositions()
    closeAllDockPanels()

    let placement = defaultDockPlacement
    let starterDock = DockConfig(
      name: "Dock 1",
      position: placement.position,
      displayPlacement: placement.displayPlacement,
      orientation: .horizontal,
      autoHideWhenDocked: false
    )
    let profile = DockProfile(name: name, docks: [starterDock])
    configManager.config.profiles.append(profile)
    configManager.config.globalShortcuts.reconcileProfiles(
      configManager.config.profiles
    )
    configManager.config.activeProfileID = profile.id
    restoreDocks()
    configManager.save()
    rebuildMenu()
  }

  @objc func renameCurrentProfile() {
    let profileID = configManager.config.activeProfileID
    guard let index = configManager.config.profiles.firstIndex(where: { $0.id == profileID }),
      let name = promptForProfileName(
        title: "Rename Profile",
        message: "Choose a name for this dock profile.",
        initialValue: configManager.config.profiles[index].name,
        excluding: profileID
      )
    else { return }

    configManager.config.profiles[index].name = name
    configManager.save()
    rebuildMenu()
  }

  @objc func deleteCurrentProfile() {
    guard configManager.config.profiles.count > 1,
      let index = configManager.config.profiles.firstIndex(where: {
        $0.id == configManager.config.activeProfileID
      })
    else { return }

    let profile = configManager.config.profiles[index]
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Delete “\(profile.name)”?"
    alert.informativeText =
      profile.docks.isEmpty
      ? "This profile is empty."
      : "This permanently removes \(profile.docks.count) dock\(profile.docks.count == 1 ? "" : "s") from the profile."
    alert.addButton(withTitle: "Cancel")
    let deleteButton = alert.addButton(withTitle: "Delete")
    deleteButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let previousActiveProfileID = configManager.config.activeProfileID
    let deletedShortcut = configManager.config.globalShortcuts.shortcut(
      forProfile: profile.id
    )
    registerUndo("Delete Profile") { target in
      target.restoreDeletedProfile(
        profile,
        at: index,
        activeProfileID: previousActiveProfileID,
        shortcut: deletedShortcut
      )
    }
    saveAllPositions()
    closeAllDockPanels()
    configManager.config.profiles.remove(at: index)
    configManager.config.globalShortcuts.reconcileProfiles(
      configManager.config.profiles
    )
    let nextIndex = min(index, configManager.config.profiles.count - 1)
    configManager.config.activeProfileID = configManager.config.profiles[nextIndex].id
    restoreDocks()
    configManager.save()
    rebuildMenu()
  }

  func restoreDeletedProfile(
    _ profile: DockProfile,
    at requestedIndex: Int,
    activeProfileID: UUID,
    shortcut: GlobalShortcut?
  ) {
    guard
      !configManager.config.profiles.contains(where: {
        $0.id == profile.id
      })
    else { return }
    saveAllPositions()
    closeAllDockPanels()
    let index = min(requestedIndex, configManager.config.profiles.count)
    configManager.config.profiles.insert(profile, at: index)
    configManager.config.globalShortcuts.reconcileProfiles(
      configManager.config.profiles
    )
    if let shortcut {
      var candidate = configManager.config.globalShortcuts
      candidate.setProfileShortcut(shortcut, for: profile.id)
      if candidate.validationError() == nil {
        configManager.config.globalShortcuts = candidate
      }
    }
    configManager.config.activeProfileID = activeProfileID
    restoreDocks()
    configManager.save()
    rebuildMenu()
  }

  func promptForProfileName(
    title: String,
    message: String,
    initialValue: String,
    excluding excludedID: UUID? = nil
  ) -> String? {
    var proposedValue = initialValue

    while true {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.messageText = title
      alert.informativeText = message

      let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
      field.stringValue = proposedValue
      field.selectText(nil)
      alert.accessoryView = field
      alert.addButton(withTitle: "Save")
      alert.addButton(withTitle: "Cancel")

      guard alert.runModal() == .alertFirstButtonReturn else { return nil }
      proposedValue = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

      if proposedValue.isEmpty {
        showProfileNameError("Profile names cannot be empty.")
        continue
      }

      let isDuplicate = configManager.config.profiles.contains {
        $0.id != excludedID
          && $0.name.compare(proposedValue, options: [.caseInsensitive, .diacriticInsensitive])
            == .orderedSame
      }
      if isDuplicate {
        showProfileNameError("A profile named “\(proposedValue)” already exists.")
        continue
      }

      return proposedValue
    }
  }

  func showProfileNameError(_ message: String) {
    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.messageText = "Choose Another Name"
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func suggestedProfileName() -> String {
    let base = "Profile"
    var number = configManager.config.profiles.count + 1
    var candidate = "\(base) \(number)"
    let existing = Set(configManager.config.profiles.map { $0.name.lowercased() })

    while existing.contains(candidate.lowercased()) {
      number += 1
      candidate = "\(base) \(number)"
    }
    return candidate
  }

}
