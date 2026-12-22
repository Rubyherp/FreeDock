import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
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
