import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func confirmAndImportSystemDockApps(into id: UUID) {
    guard let dockIndex = configManager.config.docks.firstIndex(where: { $0.id == id }) else {
      return
    }

    let loadResult: SystemDockLoadResult
    do {
      loadResult = try SystemDockImporter.loadPinnedApps()
    } catch {
      showSystemDockImportNotice(
        title: "Couldn’t Read the macOS Dock",
        message: error.localizedDescription
      )
      return
    }

    guard !loadResult.apps.isEmpty else {
      let unavailableDetail =
        loadResult.unavailableCount > 0
        ? " \(loadResult.unavailableCount) pinned \("app".pluralised(loadResult.unavailableCount)) \("is".agreeing(loadResult.unavailableCount, plural: "are")) no longer available."
        : ""
      showSystemDockImportNotice(
        title: "No Apps Found",
        message:
          "FreeDock couldn’t find any installed apps pinned in the macOS Dock.\(unavailableDetail)"
      )
      return
    }

    let dock = configManager.config.docks[dockIndex]
    let plan = SystemDockImporter.planImport(
      apps: loadResult.apps,
      existingItems: dock.items
    )
    guard !plan.items.isEmpty else {
      let unavailableDetail =
        loadResult.unavailableCount > 0
        ? " \(loadResult.unavailableCount) unavailable \("app".pluralised(loadResult.unavailableCount)) \("was".agreeing(loadResult.unavailableCount, plural: "were")) skipped."
        : ""
      showSystemDockImportNotice(
        title: "Already Up to Date",
        message:
          "Every available app from the macOS Dock is already in “\(dock.name)”.\(unavailableDetail)"
      )
      return
    }

    let count = plan.items.count
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.messageText = "Import \(count) \("app".pluralised(count)) into “\(dock.name)”?"
    var details =
      "The apps will be added after the dock’s existing items. Nothing will be replaced, and the macOS Dock will not be changed."
    if plan.skippedCount > 0 {
      details +=
        " \(plan.skippedCount) \("app".pluralised(plan.skippedCount)) \("was".agreeing(plan.skippedCount, plural: "were")) skipped because \("it is".agreeing(plan.skippedCount, plural: "they are")) already present."
    }
    if loadResult.unavailableCount > 0 {
      details +=
        " \(loadResult.unavailableCount) unavailable \("app".pluralised(loadResult.unavailableCount)) \("was".agreeing(loadResult.unavailableCount, plural: "were")) skipped."
    }
    alert.informativeText = details
    alert.addButton(withTitle: "Cancel")
    alert.addButton(withTitle: "Import")
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let previous = dock
    var updated = dock
    updated.items.append(contentsOf: plan.items)
    configManager.config.docks[dockIndex] = updated
    preferencesStore?.replaceDock(updated)
    reconcileDockRuntime(from: previous, to: updated)
    configManager.save()
    refreshPreferencesSnapshot()

    var resultMessage = "Added \(count) \("app".pluralised(count)) to “\(dock.name)”."
    if plan.skippedCount > 0 {
      resultMessage +=
        " \(plan.skippedCount) \("app".pluralised(plan.skippedCount)) \("was".agreeing(plan.skippedCount, plural: "were")) already present."
    }
    if loadResult.unavailableCount > 0 {
      resultMessage +=
        " \(loadResult.unavailableCount) unavailable \("app".pluralised(loadResult.unavailableCount)) \("was".agreeing(loadResult.unavailableCount, plural: "were")) skipped."
    }
    let completedMessage = resultMessage
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
      self?.showSystemDockImportNotice(
        title: "Import Complete",
        message: completedMessage
      )
    }
  }

  func showSystemDockImportNotice(title: String, message: String) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func confirmAndResetDockSettings(_ id: UUID) {
    guard let dock = configManager.config.docks.first(where: { $0.id == id }) else { return }

    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Reset settings for “\(dock.name)”?"
    alert.informativeText =
      "Appearance, icon layout, orientation, indicators, and auto-hide will return to their defaults. The dock’s name, pinned items, and saved position will stay unchanged."
    alert.addButton(withTitle: "Cancel")
    let resetButton = alert.addButton(withTitle: "Reset")
    resetButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let previous = dock.settings
    registerUndo("Reset Dock Settings") { target in
      target.applyDockSettings(previous, to: [id])
    }
    applyDockSettings(DockConfig.defaultSettings, to: [id])
  }

  func confirmAndCopyDockSettingsToAll(_ sourceID: UUID) {
    let docks = configManager.config.docks
    guard let source = docks.first(where: { $0.id == sourceID }) else { return }
    let targetIDs = docks.filter { $0.id != sourceID }.map(\.id)
    guard !targetIDs.isEmpty else { return }

    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.messageText = "Copy “\(source.name)” settings?"
    alert.informativeText =
      "This replaces the visible settings on \(targetIDs.count) other \("dock".pluralised(targetIDs.count)) in the current profile. Dock names, pinned items, and saved positions will stay unchanged."
    alert.addButton(withTitle: "Cancel")
    alert.addButton(withTitle: "Copy")
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let previous = Dictionary(
      uniqueKeysWithValues: docks.map { ($0.id, $0.settings) })
    registerUndo("Copy Dock Settings") { target in
      for (id, settings) in previous {
        target.applyDockSettings(settings, to: [id])
      }
    }
    applyDockSettings(source.settings, to: Set(targetIDs))
  }

  func promptToSaveDockTheme(from dockID: UUID) {
    guard
      let dock = configManager.config.docks.first(where: {
        $0.id == dockID
      })
    else { return }
    var proposedValue = "\(dock.name) Style"

    while true {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.messageText = "Save Appearance Theme"
      alert.informativeText =
        "Save this dock’s style, opacity, blur, corners, and shadow for reuse on any dock or profile."
      let field = NSTextField(
        frame: NSRect(x: 0, y: 0, width: 240, height: 24)
      )
      field.stringValue = proposedValue
      field.selectText(nil)
      alert.accessoryView = field
      alert.addButton(withTitle: "Save")
      alert.addButton(withTitle: "Cancel")
      guard alert.runModal() == .alertFirstButtonReturn else { return }

      proposedValue = field.stringValue.trimmingCharacters(
        in: .whitespacesAndNewlines
      )
      if proposedValue.isEmpty {
        showThemeError("Theme names cannot be empty.")
        continue
      }
      let duplicate = configManager.config.themes.contains {
        $0.name.compare(
          proposedValue,
          options: [.caseInsensitive, .diacriticInsensitive]
        ) == .orderedSame
      }
      if duplicate {
        showThemeError("A theme named “\(proposedValue)” already exists.")
        continue
      }

      configManager.config.themes.append(
        DockTheme(name: proposedValue, dock: dock)
      )
      configManager.save()
      refreshPreferencesSnapshot()
      return
    }
  }

  func applyDockTheme(_ themeID: UUID, to dockID: UUID) {
    guard
      let theme = configManager.config.themes.first(where: {
        $0.id == themeID
      }),
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == dockID
      })
    else { return }

    let previous = configManager.config.docks[index]
    var updated = previous
    theme.apply(to: &updated)
    guard updated != previous else { return }
    configManager.config.docks[index] = updated
    preferencesStore?.replaceDock(updated)
    reconcileDockRuntime(from: previous, to: updated)
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func confirmAndDeleteDockTheme(_ themeID: UUID) {
    guard
      let index = configManager.config.themes.firstIndex(where: {
        $0.id == themeID
      })
    else { return }
    let theme = configManager.config.themes[index]
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Delete “\(theme.name)”?"
    alert.informativeText = "Docks already using this appearance will not change."
    alert.addButton(withTitle: "Cancel")
    let deleteButton = alert.addButton(withTitle: "Delete")
    deleteButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    registerUndo("Delete Theme") { target in
      let insertionIndex = min(index, target.configManager.config.themes.count)
      target.configManager.config.themes.insert(theme, at: insertionIndex)
      target.configManager.save()
      target.refreshPreferencesSnapshot()
    }
    configManager.config.themes.remove(at: index)
    configManager.save()
    rebuildMenu()
  }

  func showThemeError(_ message: String) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Theme Not Saved"
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func applyDockSettings(_ settings: DockSettings, to targetIDs: Set<UUID>) {
    var docks = configManager.config.docks
    var transitions: [(previous: DockConfig, updated: DockConfig)] = []

    for index in docks.indices where targetIDs.contains(docks[index].id) {
      let previous = docks[index]
      docks[index].apply(settings: settings)
      if docks[index] != previous {
        transitions.append((previous, docks[index]))
      }
    }

    guard !transitions.isEmpty else { return }
    configManager.config.docks = docks

    for transition in transitions {
      reconcileDockRuntime(from: transition.previous, to: transition.updated)
    }

    configManager.save()
    rebuildMenu()
  }

  @objc func changeIconSize(_ sender: NSMenuItem) {
    guard let selection = sender.representedObject as? IconSizeSelection else { return }

    applyDockPreference(.iconSize(selection.size), to: selection.dockID)
  }

  func applyDockPreference(_ change: DockPreferenceChange, to dockID: UUID) {
    var docks = configManager.config.docks
    guard let index = docks.firstIndex(where: { $0.id == dockID }) else { return }

    let previous = docks[index]
    docks[index].apply(change)
    let updated = docks[index]
    guard previous != updated else { return }
    configManager.config.docks = docks
    preferencesStore?.replaceDock(updated)
    reconcileDockRuntime(from: previous, to: updated)

    configManager.save()

    switch change {
    case .iconSize, .autoHideWhenDocked:
      scheduleMenuRefresh()
    case .orientation, .magnificationEnabled, .magnification,
      .itemSpacing, .appearance, .surfaceOpacity, .blurStyle,
      .cornerRadius, .shadowStrength, .showRunningIndicators,
      .showDynamicApplications, .dynamicApplicationLimit,
      .autoHideDelay, .revealDelay, .hideInFullscreen, .quickLaunchAllDocks:
      break
    }
  }

}
