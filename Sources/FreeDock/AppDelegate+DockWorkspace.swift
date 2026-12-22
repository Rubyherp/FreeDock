import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func reconcileDockRuntime(from previous: DockConfig, to updated: DockConfig) {
    if previous.showDynamicApplications != updated.showDynamicApplications {
      configureRecentApplicationTracking()
    }
    let dockID = updated.id
    guard previous != updated else { return }

    if previous.orientation != updated.orientation {
      rebuildVisibleDock(dockID, using: updated)
      return
    }

    dockStates[dockID]?.apply(updated)
    if let panel = dockPanels[dockID] {
      panel.autoHideDelay = updated.autoHideDelay
      panel.revealDelay = updated.revealDelay
      panel.hideInFullscreen = updated.hideInFullscreen
    }

    let geometryChanged =
      previous.iconSize != updated.iconSize
      || previous.magnificationEnabled != updated.magnificationEnabled
      || previous.magnification != updated.magnification
      || previous.itemSpacing != updated.itemSpacing
      || previous.items != updated.items
      || previous.showDynamicApplications
        != updated.showDynamicApplications
      || previous.dynamicApplicationLimit
        != updated.dynamicApplicationLimit
    let autoHideChanged = previous.autoHideWhenDocked != updated.autoHideWhenDocked

    if geometryChanged {
      if autoHideChanged, dockPanels[dockID] != nil {
        pendingAutoHideUpdates[dockID] = (
          enabled: updated.autoHideWhenDocked,
          orientation: updated.orientation
        )
      }
      scheduleDockResize(dockID)
    } else if autoHideChanged {
      updateAutoHideRuntime(
        for: dockID,
        enabled: updated.autoHideWhenDocked,
        orientation: updated.orientation
      )
    } else if previous.autoHideDelay != updated.autoHideDelay {
      dockPanels[dockID]?.scheduleAutoHide()
    }
  }

  func scheduleDockResize(_ dockID: UUID) {
    guard let panel = dockPanels[dockID] else { return }
    // Coalesce continuous slider input instead of debouncing it until the
    // pointer stops. One pending frame always measures the latest state.
    guard dockResizeWorkItems[dockID] == nil else { return }

    panel.revealImmediately()

    let work = DispatchWorkItem { [weak self, weak panel] in
      guard let self else { return }
      guard let panel else {
        self.pendingAutoHideUpdates.removeValue(forKey: dockID)
        self.dockResizeWorkItems.removeValue(forKey: dockID)
        return
      }
      panel.resizeToFitContent()

      if self.pendingAutoHideUpdates[dockID] == nil {
        self.updateAutoHideGeometry(for: panel)
        if panel.autoHideWhenDocked {
          panel.scheduleAutoHide()
        }
      }

      _ = self.persistPanelPlacement(panel, userInitiated: false)
      self.configManager.save()
      self.dockResizeWorkItems.removeValue(forKey: dockID)

      if let pending = self.pendingAutoHideUpdates.removeValue(forKey: dockID) {
        self.updateAutoHideRuntime(
          for: dockID,
          enabled: pending.enabled,
          orientation: pending.orientation
        )
      }
    }
    dockResizeWorkItems[dockID] = work
    DispatchQueue.main.asyncAfter(deadline: .now() + (1.0 / 60.0), execute: work)
  }

  func cancelDockResizeWork(for dockID: UUID) {
    dockResizeWorkItems[dockID]?.cancel()
    dockResizeWorkItems.removeValue(forKey: dockID)
    liveDockResizeWorkItems[dockID]?.cancel()
    liveDockResizeWorkItems.removeValue(forKey: dockID)
    dockResizeFinishWorkItems[dockID]?.cancel()
    dockResizeFinishWorkItems.removeValue(forKey: dockID)
    activeDockResizeIDs.remove(dockID)
  }

  func updateAutoHideRuntime(
    for dockID: UUID,
    enabled: Bool,
    orientation: Orientation
  ) {
    guard let panel = dockPanels[dockID] else { return }

    if !enabled {
      panel.revealImmediately()
    }
    panel.autoHideWhenDocked = enabled
    guard enabled else {
      _ = persistPanelPlacement(panel, userInitiated: false)
      configManager.save()
      return
    }

    panel.revealImmediately()
    let screen = effectiveScreen(for: panel)
    let dockedFrame = frameDockedToNearestEdge(
      panel.frameForPersistence,
      orientation: orientation,
      on: screen
    )
    panel.setFrame(dockedFrame, display: true, animate: true)
    _ = persistPanelPlacement(panel, userInitiated: false)
    configManager.save()

    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
      [weak self, weak panel] in
      guard let self, let panel else { return }
      self.updateAutoHideGeometry(for: panel)
      panel.scheduleAutoHide()
    }
  }

  func rebuildVisibleDock(_ dockID: UUID, using config: DockConfig) {
    guard dockPanels[dockID] != nil else { return }

    tearDownDock(dockID, previewScope: .dockOnly, persistsPlacementFirst: true)

    let rebuiltConfig =
      configManager.config.docks.first(where: {
        $0.id == dockID
      }) ?? config
    showDock(rebuiltConfig)
  }

  func showDock(_ config: DockConfig) {
    let rect = NSRect(
      origin: config.position,
      size: NSSize(width: 400, height: 70))
    let panel = DockPanel(dockID: config.id, contentRect: rect)

    let dockID = config.id
    let state = DockState(config: config)
    dockStates[config.id] = state

    let content = DockContentView(
      panel: panel,
      profileID: configManager.config.activeProfileID,
      items: Binding(
        get: { self.configManager.config.docks.first(where: { $0.id == dockID })?.items ?? [] },
        set: { newItems in
          self.replaceDockItems(newItems, for: dockID)
        }
      ),
      orientation: config.orientation,
      state: state,
      itemDragCoordinator: itemDragCoordinator,
      actions: DockContentActions(
        onItemActivation: { [weak self, weak panel] item, sourceRect in
          guard let self, let panel else { return }
          let restoredHiddenProfile = self.endQuickLaunch(
            ifDockID: dockID,
            reactivatePreviousApplication: false,
            restoreHiddenProfile: false
          )
          if restoredHiddenProfile, item.kind == .folder {
            self.hideRestoredDocksAfterFolderStack = true
          }
          self.activateDockItem(
            item,
            sourceRect: sourceRect,
            in: panel
          )
          if restoredHiddenProfile
            && (item.kind != .folder
              || self.folderStackController == nil)
          {
            self.hideDocksRestoredForQuickLaunch()
          }
        },
        onItemTransfer: { [weak self] session, destination, operation in
          guard let self else { return false }
          return self.transferDockItem(
            session,
            to: dockID,
            destination: destination,
            operation: operation
          )
        },
        onQuickLaunchDismiss: { [weak self] in
          self?.endQuickLaunch(
            ifDockID: dockID,
            reactivatePreviousApplication: true
          )
        },
        onAddItemsRequested: { [weak self] in
          self?.chooseDockItems(for: dockID)
        },
        onAddSmartStackRequested: { [weak self] source in
          self?.addSmartStack(source, to: dockID)
        },
        onFolderOptionsChanged: { [weak self] itemID, options in
          self?.updateFolderStackOptions(
            options,
            for: itemID,
            in: dockID
          )
        },
        hasRecentFiles: { [weak self] in
          !(self?.configManager.config.recentFiles.isEmpty ?? true)
        },
        onClearRecentFilesRequested: { [weak self] in
          self?.confirmAndClearRecentFiles()
        },
        onOpenDocumentWithApplication: {
          [weak self] item, applicationURL in
          self?.openThroughFreeDock(
            URL(fileURLWithPath: item.path),
            withApplicationAt: applicationURL
          )
        },
        onOpenFilesWithApplication: {
          [weak self] item, fileURLs in
          guard let self,
            let applicationURL = item.fileURL
          else {
            return false
          }
          return self.openFilesThroughFreeDock(
            fileURLs,
            withApplicationAt: applicationURL,
            applicationName: item.label,
            presentsValidationErrors: false
          )
        },
        onCanOpenFilesWithApplication: {
          [weak self] item, fileURLs in
          guard let self,
            let applicationURL = item.fileURL
          else {
            return false
          }
          return self.canOpenFilesThroughFreeDock(
            fileURLs,
            withApplicationAt: applicationURL,
            applicationName: item.label
          )
        },
        onChooseFilesForApplication: {
          [weak self, weak panel] item in
          guard let self, let panel else { return }
          self.chooseFilesToOpen(
            with: item,
            from: panel
          )
        },
        onCanMoveFilesToTrash: { urls in
          TrashController.canRecycle(urls)
        },
        onMoveFilesToTrash: { [weak self] urls in
          TrashController.recycle(urls) { errorMessage in
            guard let errorMessage else { return }
            self?.showTrashError(
              title: "Some Items Couldn’t Be Moved to Trash",
              message: errorMessage
            )
          }
        },
        onEmptyTrashRequested: { [weak self] in
          self?.confirmAndEmptyTrash()
        },
        onRenameItemRequested: { [weak self] item in
          self?.promptToRenameDockItem(item, in: dockID)
        },
        onChooseCustomIconRequested: { [weak self] item in
          self?.chooseCustomIcon(for: item, in: dockID)
        },
        onRestoreOriginalIconRequested: { [weak self] item in
          self?.updateCustomIcon(nil, for: item.id, in: dockID)
        },
        onApplicationHoverChanged: {
          [weak self, weak panel] item, sourceRect, hovering in
          guard let self, let panel else { return }
          if hovering {
            self.windowPreviewController.hoverBegan(
              item: item,
              presentation:
                DockItemPresentation.resolve(item),
              sourceRect: sourceRect,
              sourceDock: panel
            )
          } else {
            self.windowPreviewController.hoverEnded(
              itemID: item.id
            )
          }
        },
        onShowApplicationWindows: {
          [weak self, weak panel] item, sourceRect in
          guard let self, let panel else { return }
          self.windowPreviewController.showExplicit(
            item: item,
            presentation:
              DockItemPresentation.resolve(item),
            sourceRect: sourceRect,
            sourceDock: panel
          )
        },
        onEnableWindowThumbnails: { [weak self] in
          self?.windowPreviewController
            .enableWindowThumbnails()
        },
        isWindowPreviewAccessibilityTrusted: {
          [weak self] in
          self?.windowPreviewController
            .isAccessibilityTrusted ?? false
        },
        isWindowPreviewScreenCaptureTrusted: {
          [weak self] in
          self?.windowPreviewController
            .isScreenCaptureTrusted ?? false
        },
        onDismissWindowPreview: { [weak self] in
          self?.windowPreviewController.close(
            forDockID: dockID,
            resetNativeController: false
          )
        }
      )
    )

    panel.dockOrientation = config.orientation
    panel.onQuickLaunchClose = { [weak self] in
      self?.endQuickLaunch(ifDockID: dockID, reactivatePreviousApplication: true)
    }
    panel.autoHideDelay = config.autoHideDelay
    panel.revealDelay = config.revealDelay
    panel.hideInFullscreen = config.hideInFullscreen
    panel.autoHideWhenDocked = config.autoHideWhenDocked
    panel.setContentView(content)
    panel.dockDelegate = self
    panel.setPositionLocked(lockPositions)
    dockPanels[config.id] = panel
    panel.panelFileDropHandler = { [weak self] urls in
      self?.addDroppedApplications(urls, to: config.id) ?? false
    }

    if let resolution = displayResolution(
      for: config,
      panelFrame: panel.frameForPersistence
    ) {
      placePanel(
        panel,
        using: config,
        on: resolution.screen,
        display: resolution.display,
        isFallback: resolution.isFallback,
        animate: false
      )
      if !resolution.isFallback {
        _ = mirrorPanelPosition(panel, on: resolution.display)
      }
    } else {
      panel.clampToVisibleFrame(on: DockDisplayManager.primaryScreen)
    }

    // Ordered front through the fullscreen policy so a dock restored while a
    // fullscreen space is active stays out of sight instead of painting over it.
    panel.showRespectingFullscreenPolicy()
    configManager.save()
  }

  func restoreDocks() {
    let performanceInterval = PerformanceTrace.begin("DockRestore")
    defer { PerformanceTrace.end(performanceInterval) }
    for dock in configManager.config.docks {
      showDock(dock)
    }
  }

  func beginDockItemDragInteraction() {
    endDockItemDragInteraction()
    for (dockID, panel) in dockPanels {
      itemDragInteractionTokens[dockID] =
        panel.beginTransientInteraction()
    }
  }

  func endDockItemDragInteraction() {
    let tokens = itemDragInteractionTokens
    itemDragInteractionTokens.removeAll()
    for (dockID, token) in tokens {
      dockPanels[dockID]?.endTransientInteraction(token)
    }
  }

  func saveAllPositions() {
    endQuickLaunch(reactivatePreviousApplication: true)
    for panel in dockPanels.values {
      guard
        let display = DockDisplayGeometry.bestDisplay(
          for: panel.frameForPersistence,
          among: DockDisplayManager.connectedDisplays
        )
      else {
        continue
      }
      _ = mirrorPanelPosition(panel, on: display)
    }
  }

  func closeAllDockPanels() {
    TooltipManager.shared.hide()
    windowPreviewController.close(resetNativeController: true)
    itemDragCoordinator.cancel()
    hideRestoredDocksAfterFolderStack = false
    endQuickLaunch(reactivatePreviousApplication: false)
    closeFolderStack()
    for work in dockResizeWorkItems.values {
      work.cancel()
    }
    dockResizeWorkItems.removeAll()
    for work in liveDockResizeWorkItems.values {
      work.cancel()
    }
    liveDockResizeWorkItems.removeAll()
    for work in dockResizeFinishWorkItems.values {
      work.cancel()
    }
    dockResizeFinishWorkItems.removeAll()
    activeDockResizeIDs.removeAll()
    pendingAutoHideUpdates.removeAll()
    for id in Array(dockPanels.keys) {
      tearDownDock(id, previewScope: .none)
    }
  }

  /// Destroys the panel for `id` and every per-dock runtime it owns.
  func tearDownDock(
    _ id: UUID,
    previewScope: DockTeardownPreviewScope = .allDocks,
    persistsPlacementFirst: Bool = false
  ) {
    if previewScope == .dockOnly {
      windowPreviewController.close(
        forDockID: id,
        resetNativeController: false)
    }
    endQuickLaunch(
      ifDockID: id,
      reactivatePreviousApplication: false
    )
    closeFolderStack(for: id)
    cancelDockResizeWork(for: id)
    pendingAutoHideUpdates.removeValue(forKey: id)
    // A destroyed panel must not leave its window preview, its event monitors
    // or a `.presented` hover session behind.
    if previewScope == .allDocks {
      windowPreviewController.close(resetNativeController: true)
    }
    if persistsPlacementFirst, let panel = dockPanels[id] {
      _ = persistPanelPlacement(panel, userInitiated: false)
      panel.revealImmediately()
    }
    dockPanels[id]?.tearDown()
    dockPanels.removeValue(forKey: id)
    dockStates.removeValue(forKey: id)
    runtimeDisplayStates.removeValue(forKey: id)
  }
}

enum DockTeardownPreviewScope {
  case allDocks
  case dockOnly
  case none
}
