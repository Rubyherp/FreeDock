import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  private static let exportPrivacyNotice =
    "Recent activity stays on this Mac. Review pinned paths, bookmarks and automation rules before sharing this file."

  func exportConfiguration() {
    saveAllPositions()
    runJSONExport(
      title: "Export FreeDock Configuration",
      defaultName: "FreeDock Configuration.json",
      failureTitle: "Couldn’t Export Configuration"
    ) {
      try ConfigFileCodec.encode(configManager.config)
    }
  }

  func importConfiguration() {
    guard
      let url = chooseJSONFile(
        title: "Import FreeDock Configuration",
        prompt: "Choose"
      )
    else { return }

    let imported: AppConfig
    do {
      imported = try ConfigFileCodec.decodeForImport(
        Data(contentsOf: url), keepingHistoryOf: configManager.config)
    } catch {
      showFileOperationError(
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
      "This file contains \(profileCount) \("profile".pluralised(profileCount)) and \(dockCount) \("dock".pluralised(dockCount)). Your current configuration will be kept in freedock.json.bak."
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
    lockPositions = imported.lockPositions
    configureRecentApplicationTracking()
    configManager.saveNow()
    restoreDocks()
    rebuildMenu()
  }

  func confirmAndRestoreLastWorkingConfiguration() {
    guard configManager.hasRecoverableBackup else {
      presentNotice(
        title: "No Recovery Backup Available",
        message:
          "FreeDock creates recovery history after configuration changes. There is not a valid earlier version to restore yet.",
        style: .informational
      )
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
      lockPositions = configManager.config.lockPositions
      configureRecentApplicationTracking()
      configureProfileAutomation()
      restoreDocks()
      rebuildMenu()
    }
  }

  func showAutomaticRecoveryNotice(generation: Int) {
    let version =
      generation == 0
      ? "the newest automatic backup"
      : "an earlier automatic backup"
    presentNotice(
      title: "FreeDock Recovered Your Configuration",
      message:
        "The main configuration file could not be read, so FreeDock restored \(version). Your docks and profiles are safe, and the damaged file has been repaired.",
      style: .informational
    )
  }

  func exportActiveProfile() {
    saveAllPositions()
    guard
      let profile = configManager.config.profiles.first(where: {
        $0.id == configManager.config.activeProfileID
      })
    else { return }

    runJSONExport(
      title: "Export FreeDock Profile",
      defaultName: "\(profile.name) FreeDock Profile.json",
      failureTitle: "Couldn’t Export Profile"
    ) {
      let archive = DockProfileArchive(
        profile: profile,
        shortcut: configManager.config.globalShortcuts.shortcut(
          forProfile: profile.id
        )
      )
      return try ProfileFileCodec.encode(archive)
    }
  }

  func importProfile() {
    guard
      let url = chooseJSONFile(
        title: "Import FreeDock Profile",
        prompt: "Import"
      )
    else { return }

    let archive: DockProfileArchive
    do {
      archive = try ProfileFileCodec.decode(Data(contentsOf: url))
    } catch {
      showFileOperationError(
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
    return NameUniqueness.unique(
      base,
      taken: configManager.config.profiles.map(\.name)
    )
  }

  func runJSONExport(
    title: String,
    defaultName: String,
    failureTitle: String,
    data: () throws -> Data
  ) {
    let panel = NSSavePanel()
    panel.title = title
    panel.message = Self.exportPrivacyNotice
    panel.prompt = "Export"
    panel.nameFieldStringValue = defaultName
    panel.allowedContentTypes = [.json]
    panel.canCreateDirectories = true

    guard panel.runModal() == .OK, let url = panel.url else { return }

    do {
      try data().write(to: url, options: .atomic)
    } catch {
      showFileOperationError(title: failureTitle, error: error)
    }
  }

  func chooseJSONFile(title: String, prompt: String) -> URL? {
    let panel = NSOpenPanel()
    panel.title = title
    panel.prompt = prompt
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    guard panel.runModal() == .OK, let url = panel.url else { return nil }
    return url
  }

  func showFileOperationError(title: String, error: Error) {
    presentNotice(
      title: title, message: error.localizedDescription, style: .warning)
  }

}
