import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func chooseDockItems(for dockID: UUID) {
    guard configManager.config.docks.contains(where: { $0.id == dockID }) else {
      return
    }

    windowPreviewController.close(resetNativeController: false)
    closeFolderStack()
    let sourceDock = dockPanels[dockID]
    let interactionToken = sourceDock?.beginTransientInteraction()
    let openPanel = NSOpenPanel()
    openPanel.title = "Add Items to FreeDock"
    openPanel.message = "Choose applications, documents, or folders to pin."
    openPanel.prompt = "Add"
    openPanel.canChooseFiles = true
    openPanel.canChooseDirectories = true
    openPanel.allowsMultipleSelection = true
    openPanel.resolvesAliases = true
    openPanel.treatsFilePackagesAsDirectories = false

    let completion: (NSApplication.ModalResponse) -> Void = {
      [weak self, weak sourceDock] response in
      if let interactionToken {
        sourceDock?.endTransientInteraction(interactionToken)
      }
      guard response == .OK, let self else { return }

      let currentItems =
        self.configManager.config.docks.first(where: {
          $0.id == dockID
        })?.items ?? []
      let plan = DockItemPlanner.planAdding(
        urls: openPanel.urls,
        to: currentItems
      )
      guard plan.addedCount > 0 else {
        NSSound.beep()
        return
      }
      self.replaceDockItems(plan.items, for: dockID)
    }

    if let preferencesWindow = preferencesWindowController?.window,
      preferencesWindow.isVisible
    {
      openPanel.beginSheetModal(
        for: preferencesWindow,
        completionHandler: completion
      )
    } else {
      openPanel.begin(completionHandler: completion)
    }
  }

  /// Adds apps dropped anywhere on a dock panel, including the areas SwiftUI
  /// does not own.
  @discardableResult
  func addDroppedApplications(_ urls: [URL], to dockID: UUID) -> Bool {
    guard
      let dock = configManager.config.docks.first(where: { $0.id == dockID })
    else {
      return false
    }
    let plan = DockItemPlanner.planAdding(urls: urls, to: dock.items)
    guard plan.addedCount > 0 else {
      NSSound.beep()
      return false
    }
    replaceDockItems(plan.items, for: dockID)
    return true
  }

  func addSmartStack(
    _ source: SmartStackSource,
    to dockID: UUID
  ) {
    guard
      let dock = configManager.config.docks.first(where: {
        $0.id == dockID
      })
    else {
      return
    }

    let plan = DockItemPlanner.planAdding(
      smartStack: source,
      to: dock.items
    )
    guard plan.addedCount > 0 else {
      NSSound.beep()
      return
    }
    replaceDockItems(plan.items, for: dockID)
  }

  func addTrash(to dockID: UUID) {
    guard
      let dock = configManager.config.docks.first(where: {
        $0.id == dockID
      })
    else { return }
    let plan = DockItemPlanner.planAddingTrash(to: dock.items)
    guard plan.addedCount > 0 else {
      NSSound.beep()
      return
    }
    replaceDockItems(plan.items, for: dockID)
  }

  func replaceDockItems(
    _ items: [DockItem],
    for dockID: UUID,
    preservingOpenFolderStack: Bool = false
  ) {
    guard
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == dockID
      })
    else {
      return
    }

    let previous = configManager.config.docks[index]
    guard previous.items != items else { return }
    let removedItemIDs = Set(previous.items.map(\.id))
      .subtracting(items.map(\.id))
    if !removedItemIDs.isEmpty {
      let profileID = configManager.config.activeProfileID
      registerUndo("Remove Dock Item") { target in
        target.restoreDockItems(
          previous.items,
          dockID: dockID,
          profileID: profileID
        )
      }
    }
    var updated = previous
    updated.items = items
    configManager.config.docks[index] = updated

    if let controller = folderStackController,
      controller.dockID == dockID
    {
      let matchingItem = items.first { $0.id == controller.itemID }
      if !preservingOpenFolderStack || matchingItem?.kind != .folder {
        closeFolderStack()
      }
    }

    preferencesStore?.replaceDock(updated)
    reconcileDockRuntime(from: previous, to: updated)
    configManager.save()
    refreshPreferencesSnapshot()
    if !removedItemIDs.isEmpty {
      rebuildMenu()
    }
  }

  func restoreDockItems(
    _ items: [DockItem],
    dockID: UUID,
    profileID: UUID
  ) {
    guard
      let profileIndex = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      }),
      let dockIndex = configManager.config.profiles[profileIndex]
        .docks.firstIndex(where: { $0.id == dockID })
    else { return }
    let previous = configManager.config.profiles[profileIndex].docks[dockIndex]
    var restored = previous
    restored.items = items
    configManager.config.profiles[profileIndex].docks[dockIndex] = restored
    if profileID == configManager.config.activeProfileID {
      preferencesStore?.replaceDock(restored)
      reconcileDockRuntime(from: previous, to: restored)
    }
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func promptToRenameDockItem(
    _ item: DockItem,
    in dockID: UUID
  ) {
    guard item.kind != .separator, item.kind != .trash else { return }
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.messageText = "Rename Dock Item"
    alert.informativeText = "Enter a custom label, or leave it empty to use the original name."
    let field = NSTextField(
      frame: NSRect(x: 0, y: 0, width: 240, height: 24)
    )
    field.stringValue = DockItemPresentation.resolve(item).displayName
    field.selectText(nil)
    alert.accessoryView = field
    alert.addButton(withTitle: "Save")
    alert.addButton(withTitle: "Cancel")
    guard alert.runModal() == .alertFirstButtonReturn else { return }

    var updatedItems =
      configManager.config.docks.first(where: {
        $0.id == dockID
      })?.items ?? []
    guard
      let index = updatedItems.firstIndex(where: {
        $0.id == item.id
      })
    else { return }
    let label = field.stringValue.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    updatedItems[index].label = label.isEmpty ? nil : label
    replaceDockItems(updatedItems, for: dockID)
  }

  func chooseCustomIcon(
    for item: DockItem,
    in dockID: UUID
  ) {
    guard item.kind != .separator, item.kind != .trash else { return }
    let panel = NSOpenPanel()
    panel.title = "Choose an Icon for \(DockItemPresentation.resolve(item).displayName)"
    panel.prompt = "Choose Icon"
    panel.allowedContentTypes = [.image]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    guard panel.runModal() == .OK,
      let url = panel.url,
      let iconData = DockItemIconEncoder.encodeImage(at: url)
    else {
      if panel.url != nil {
        showCustomIconError()
      }
      return
    }
    updateCustomIcon(iconData, for: item.id, in: dockID)
  }

  func updateCustomIcon(
    _ data: Data?,
    for itemID: DockItem.ID,
    in dockID: UUID
  ) {
    var updatedItems =
      configManager.config.docks.first(where: {
        $0.id == dockID
      })?.items ?? []
    guard
      let index = updatedItems.firstIndex(where: {
        $0.id == itemID
      })
    else { return }
    updatedItems[index].customIconData = data
    replaceDockItems(updatedItems, for: dockID)
  }

  func showCustomIconError() {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Icon Couldn’t Be Used"
    alert.informativeText =
      "Choose a valid image smaller than 10 MB. FreeDock stores a portable optimized copy in its configuration."
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func transferDockItem(
    _ session: DockItemDragSession,
    to targetDockID: UUID,
    destination: DockItemTransferDestination,
    operation: DockItemTransferOperation
  ) -> Bool {
    guard itemDragCoordinator.activeSession == session,
      session.profileID == configManager.config.activeProfileID,
      dockPanels[session.sourceDockID] != nil,
      dockPanels[targetDockID] != nil
    else {
      itemDragCoordinator.finish(sessionID: session.id)
      return false
    }

    var docks = configManager.config.docks
    let originalDocks = docks
    guard
      let sourceIndex = docks.firstIndex(where: {
        $0.id == session.sourceDockID
      }),
      let targetIndex = docks.firstIndex(where: {
        $0.id == targetDockID
      })
    else {
      itemDragCoordinator.finish(sessionID: session.id)
      return false
    }

    let effectiveOperation: DockItemTransferOperation =
      session.sourceDockID == targetDockID ? .move : operation
    let plan = DockItemTransferPlanner.planTransfer(
      itemID: session.itemID,
      from: docks[sourceIndex],
      to: docks[targetIndex],
      operation: effectiveOperation,
      destination: destination
    )

    switch plan.outcome {
    case .rejected:
      NSSound.beep()
      itemDragCoordinator.finish(sessionID: session.id)
      return false
    case .unchanged:
      itemDragCoordinator.finish(sessionID: session.id)
      return true
    case .moved, .copied, .removed:
      break
    }

    var changes: [(previous: DockConfig, updated: DockConfig)] = []
    if sourceIndex == targetIndex {
      let previous = docks[sourceIndex]
      var updated = previous
      updated.items = plan.sourceItems
      docks[sourceIndex] = updated
      changes.append((previous, updated))
    } else {
      let previousSource = docks[sourceIndex]
      let previousTarget = docks[targetIndex]
      var updatedSource = previousSource
      var updatedTarget = previousTarget
      updatedSource.items = plan.sourceItems
      updatedTarget.items = plan.targetItems
      docks[sourceIndex] = updatedSource
      docks[targetIndex] = updatedTarget
      if previousSource != updatedSource {
        changes.append((previousSource, updatedSource))
      }
      if previousTarget != updatedTarget {
        changes.append((previousTarget, updatedTarget))
      }
    }

    guard !changes.isEmpty else {
      itemDragCoordinator.finish(sessionID: session.id)
      return true
    }

    if case .removed = plan.outcome {
      let profileID = configManager.config.activeProfileID
      registerUndo("Remove Dock Item") { target in
        target.restoreProfileDocks(
          originalDocks,
          profileID: profileID
        )
      }
    }

    // Make both sides visible atomically before panels or Preferences
    // reconcile the transfer.
    configManager.config.docks = docks

    if let controller = folderStackController,
      changes.contains(where: {
        $0.updated.id == controller.dockID
      })
    {
      closeFolderStack()
    }

    for change in changes {
      preferencesStore?.replaceDock(change.updated)
      reconcileDockRuntime(
        from: change.previous,
        to: change.updated
      )
    }
    configManager.save()
    refreshPreferencesSnapshot()
    itemDragCoordinator.publishContentChange()
    itemDragCoordinator.finish(sessionID: session.id)
    if case .removed = plan.outcome {
      rebuildMenu()
    }
    return true
  }

  func restoreProfileDocks(
    _ docks: [DockConfig],
    profileID: UUID
  ) {
    guard
      let profileIndex = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      })
    else { return }
    configManager.config.profiles[profileIndex].docks = docks
    if profileID == configManager.config.activeProfileID {
      closeAllDockPanels()
      restoreDocks()
    }
    configManager.save()
    rebuildMenu()
  }

}
