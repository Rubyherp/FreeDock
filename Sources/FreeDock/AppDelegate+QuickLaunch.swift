import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  @objc func toggleQuickLaunch() {
    windowPreviewController.close(resetNativeController: false)
    if quickLaunchSession != nil {
      endQuickLaunch(reactivatePreviousApplication: true)
      return
    }

    closeFolderStack()
    TooltipManager.shared.hide()

    let restoredHiddenProfile = dockPanels.isEmpty
    if restoredHiddenProfile, !configManager.config.docks.isEmpty {
      restoreDocks()
      scheduleMenuRefresh()
    }

    guard let panel = quickLaunchTargetPanel(),
      let state = dockStates[panel.dockID]
    else {
      NSSound.beep()
      return
    }

    let frontmostApplication = NSWorkspace.shared.frontmostApplication
    let previousApplication =
      frontmostApplication?.processIdentifier
        == ProcessInfo.processInfo.processIdentifier
      ? nil
      : frontmostApplication
    let interactionToken = panel.beginTransientInteraction()
    panel.setPositionLocked(true)
    quickLaunchSession = QuickLaunchSession(
      dockID: panel.dockID,
      interactionToken: interactionToken,
      restingFrame: panel.frameForPersistence,
      previousApplication: previousApplication,
      restoredHiddenProfile: restoredHiddenProfile
    )

    panel.setQuickLaunchKeyMode(true)
    if configManager.config.docks.first(where: { $0.id == panel.dockID })?.quickLaunchAllDocks
      == true
    {
      var seen = Set<String>()
      state.quickLaunchItems = configManager.config.docks.flatMap(\.items).filter {
        seen.insert($0.smartStackSource.map { "stack:\($0.rawValue)" } ?? "\($0.kind):\($0.path)")
          .inserted
      }
    }
    state.presentQuickLaunch()
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    panel.orderFrontRegardless()
    resizeAfterQuickLaunchTransition(panel)
  }

  func quickLaunchTargetPanel() -> DockPanel? {
    let orderedDocks = configManager.config.docks
    if let keyPanel = orderedDocks.lazy.compactMap({
      self.dockPanels[$0.id]
    }).first(where: \.isKeyWindow) {
      return keyPanel
    }

    let pointer = NSEvent.mouseLocation
    let pointerScreen = NSScreen.screens.first {
      $0.frame.contains(pointer)
    }
    let candidates = orderedDocks.enumerated().compactMap {
      order, dock -> QuickLaunchDockCandidate? in
      guard let panel = dockPanels[dock.id] else { return nil }
      return QuickLaunchDockCandidate(
        dockID: dock.id,
        frame: panel.frameForPersistence,
        configOrder: order
      )
    }
    guard
      let targetID = QuickLaunchDockRouter.targetDockID(
        for: pointer,
        pointerScreenFrame: pointerScreen?.frame,
        candidates: candidates
      )
    else {
      return nil
    }
    return dockPanels[targetID]
  }

  @discardableResult
  func endQuickLaunch(
    ifDockID dockID: UUID? = nil,
    reactivatePreviousApplication: Bool,
    restoreHiddenProfile: Bool = true
  ) -> Bool {
    guard let session = quickLaunchSession,
      dockID == nil || session.dockID == dockID
    else {
      return false
    }

    quickLaunchSession = nil
    quickLaunchResizeWorkItem?.cancel()
    quickLaunchResizeWorkItem = nil

    let panel = dockPanels[session.dockID]
    dockStates[session.dockID]?.dismissQuickLaunch()
    dockStates[session.dockID]?.quickLaunchItems = nil
    panel?.setFrame(session.restingFrame, display: true)
    panel?.endTransientInteraction(session.interactionToken)
    panel?.setPositionLocked(_lockPositions)
    if panel?.isKeyWindow == true {
      panel?.resignKey()
    }
    panel?.setQuickLaunchKeyMode(false)
    if session.restoredHiddenProfile, restoreHiddenProfile {
      hideDocksRestoredForQuickLaunch()
    } else if let panel {
      resizeAfterQuickLaunchTransition(panel)
    }

    if reactivatePreviousApplication,
      let previousApplication = session.previousApplication,
      !previousApplication.isTerminated
    {
      DispatchQueue.main.async {
        previousApplication.activate(
          options: [.activateIgnoringOtherApps]
        )
      }
    }
    return session.restoredHiddenProfile
  }

  func resizeAfterQuickLaunchTransition(_ panel: DockPanel) {
    quickLaunchResizeWorkItem?.cancel()
    let dockID = panel.dockID
    let work = DispatchWorkItem { [weak self, weak panel] in
      guard let self else { return }
      self.quickLaunchResizeWorkItem = nil
      guard let panel,
        self.dockPanels[dockID] === panel
      else {
        return
      }
      panel.resizeToFitContent()
      self.updateAutoHideGeometry(for: panel)
    }
    quickLaunchResizeWorkItem = work
    DispatchQueue.main.asyncAfter(
      deadline: .now() + (1.0 / 60.0),
      execute: work
    )
  }

  func hideDocksRestoredForQuickLaunch() {
    hideRestoredDocksAfterFolderStack = false
    quickLaunchResizeWorkItem?.cancel()
    quickLaunchResizeWorkItem = nil
    guard !dockPanels.isEmpty else { return }
    closeAllDockPanels()
    scheduleMenuRefresh()
  }

}
