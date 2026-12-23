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
    presentNotice(title: title, message: message, style: .informational)
  }
}
