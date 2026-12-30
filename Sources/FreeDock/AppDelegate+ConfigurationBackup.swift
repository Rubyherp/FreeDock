import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  private static let exportPrivacyNotice =
    "Recent activity stays on this Mac. Review pinned paths, bookmarks and automation rules before sharing this file."

  func exportConfiguration() {
    saveAllPositions()

    let panel = NSSavePanel()
    panel.title = "Export FreeDock Configuration"
    panel.message = Self.exportPrivacyNotice
    panel.prompt = "Export"
    panel.nameFieldStringValue = "FreeDock Configuration.json"
    panel.allowedContentTypes = [.json]
    panel.canCreateDirectories = true

    guard panel.runModal() == .OK, let url = panel.url else { return }

    do {
      let data = try ConfigFileCodec.encode(configManager.config)
      try data.write(to: url, options: .atomic)
    } catch {
      showConfigurationFileError(
        title: "Couldn’t Export Configuration",
        error: error
      )
    }
  }

  func importConfiguration() {
    let panel = NSOpenPanel()
    panel.title = "Import FreeDock Configuration"
    panel.prompt = "Choose"
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false

    guard panel.runModal() == .OK, let url = panel.url else { return }

    let imported: AppConfig
    do {
      imported = try ConfigFileCodec.decodeForImport(
        Data(contentsOf: url), keepingHistoryOf: configManager.config)
    } catch {
      showConfigurationFileError(
        title: "Couldn’t Import Configuration",
        error: error
      )
      return
    }

    let profileCount = imported.profiles.count
    let dockCount = imported.profiles.reduce(0) { $0 + $1.docks.count }
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Replace the current FreeDock configuration?"
    alert.informativeText =
      "This file contains \(profileCount) profile\(profileCount == 1 ? "" : "s") and \(dockCount) dock\(dockCount == 1 ? "" : "s"). Your current configuration will be kept in freedock.json.bak."
    alert.addButton(withTitle: "Cancel")
    let importButton = alert.addButton(withTitle: "Import")
    importButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    saveAllPositions()
    configManager.saveNow()
    closeAllDockPanels()
    configManager.config = imported
    // Undo closures captured the previous configuration; drop them with it.
    actionUndoManager.removeAllActions()
    _lockPositions = imported.lockPositions
    configureRecentApplicationTracking()
    configManager.saveNow()
    restoreDocks()
    rebuildMenu()
  }

  func confirmAndRestoreLastWorkingConfiguration() {
    guard configManager.hasRecoverableBackup else {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.alertStyle = .informational
      alert.messageText = "No Recovery Backup Available"
      alert.informativeText =
        "FreeDock creates recovery history after configuration changes. There is not a valid earlier version to restore yet."
      alert.addButton(withTitle: "OK")
      alert.runModal()
      return
    }

    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Restore the last working configuration?"
    alert.informativeText =
      "Profiles, docks, and settings will return to the newest valid automatic backup."
    alert.addButton(withTitle: "Cancel")
    alert.addButton(withTitle: "Restore")
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    saveAllPositions()
    closeAllDockPanels()
    Task { @MainActor in
      guard await configManager.restoreLatestBackup() else {
        restoreDocks()
        return
      }
      // Undo closures captured the previous configuration; drop them with it.
      actionUndoManager.removeAllActions()
      _lockPositions = configManager.config.lockPositions
      configureRecentApplicationTracking()
      configureProfileAutomation()
      restoreDocks()
      rebuildMenu()
    }
  }

  func showAutomaticRecoveryNotice(generation: Int) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .informational
    alert.messageText = "FreeDock Recovered Your Configuration"
    let version =
      generation == 0
      ? "the newest automatic backup"
      : "an earlier automatic backup"
    alert.informativeText =
      "The main configuration file could not be read, so FreeDock restored \(version). Your docks and profiles are safe, and the damaged file has been repaired."
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func exportActiveProfile() {
    saveAllPositions()
    guard
      let profile = configManager.config.profiles.first(where: {
        $0.id == configManager.config.activeProfileID
      })
    else { return }

    let panel = NSSavePanel()
    panel.title = "Export FreeDock Profile"
    panel.message = Self.exportPrivacyNotice
    panel.prompt = "Export"
    panel.nameFieldStringValue = "\(profile.name) FreeDock Profile.json"
    panel.allowedContentTypes = [.json]
    panel.canCreateDirectories = true
    guard panel.runModal() == .OK, let url = panel.url else { return }

    do {
      let archive = DockProfileArchive(
        profile: profile,
        shortcut: configManager.config.globalShortcuts.shortcut(
          forProfile: profile.id
        )
      )
      try ProfileFileCodec.encode(archive).write(
        to: url,
        options: .atomic
      )
    } catch {
      showConfigurationFileError(
        title: "Couldn’t Export Profile",
        error: error
      )
    }
  }

  func importProfile() {
    let panel = NSOpenPanel()
    panel.title = "Import FreeDock Profile"
    panel.prompt = "Import"
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    guard panel.runModal() == .OK, let url = panel.url else { return }

    let archive: DockProfileArchive
    do {
      archive = try ProfileFileCodec.decode(Data(contentsOf: url))
    } catch {
      showConfigurationFileError(
        title: "Couldn’t Import Profile",
        error: error
      )
      return
    }

    let name = uniqueImportedProfileName(archive.profile.name)
    let imported = archive.materializedProfile(named: name)
    saveAllPositions()
    closeAllDockPanels()
    configManager.config.profiles.append(imported)
    configManager.config.globalShortcuts.reconcileProfiles(
      configManager.config.profiles
    )
    if let shortcut = archive.shortcut {
      var candidate = configManager.config.globalShortcuts
      candidate.setProfileShortcut(shortcut, for: imported.id)
      if candidate.validationError() == nil {
        configManager.config.globalShortcuts = candidate
      }
    }
    configManager.config.activeProfileID = imported.id
    // Undo closures captured the previous configuration; drop them with it.
    actionUndoManager.removeAllActions()
    restoreDocks()
    configManager.save()
    rebuildMenu()
  }

  func uniqueImportedProfileName(_ requestedName: String) -> String {
    let trimmed = requestedName.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    let base = trimmed.isEmpty ? "Imported Profile" : trimmed
    let existing = Set(
      configManager.config.profiles.map {
        $0.name.folding(
          options: [.caseInsensitive, .diacriticInsensitive],
          locale: .current
        )
      })
    if !existing.contains(
      base.folding(
        options: [.caseInsensitive, .diacriticInsensitive],
        locale: .current
      ))
    {
      return base
    }
    var number = 2
    while existing.contains(
      "\(base) \(number)".folding(
        options: [.caseInsensitive, .diacriticInsensitive],
        locale: .current
      ))
    {
      number += 1
    }
    return "\(base) \(number)"
  }

  func showConfigurationFileError(title: String, error: Error) {
    let alert = NSAlert(error: error)
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = title
    alert.informativeText = error.localizedDescription
    alert.runModal()
  }

}
