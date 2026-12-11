import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func setPreferredDisplay(_ displayID: UUID?, for dockID: UUID) {
    guard let index = configManager.config.docks.firstIndex(where: { $0.id == dockID }) else {
      return
    }

    var dock = configManager.config.docks[index]
    if displayID == nil {
      dock.displayPlacement = nil
      if let panel = dockPanels[dockID] {
        let frame = panel.frameForPersistence
        dock.position = frame.origin
        let descriptor = DockDisplayGeometry.bestDisplay(
          for: frame,
          among: DockDisplayManager.connectedDisplays
        )
        runtimeDisplayStates[dockID] = RuntimeDisplayState(
          effectiveDisplayID: descriptor?.id,
          isUsingFallback: false
        )
      }
      configManager.config.docks[index] = dock
      preferencesStore?.replaceDock(dock)
      configManager.save()
      refreshPreferencesSnapshot()
      return
    }

    guard let displayID,
      let targetScreen = DockDisplayManager.screen(withID: displayID),
      let targetDisplay = DockDisplayManager.descriptor(for: targetScreen)
    else {
      return
    }

    let existingPlacement = dock.displayPlacement
    let panel = dockPanels[dockID]
    let currentFrame = panel?.frameForPersistence
    let currentDisplay = currentFrame.flatMap {
      DockDisplayGeometry.bestDisplay(
        for: $0,
        among: DockDisplayManager.connectedDisplays
      )
    }
    let normalizedCenter =
      if let currentFrame, let currentDisplay {
        DockDisplayGeometry.normalizedCenter(
          of: currentFrame,
          in: currentDisplay.visibleFrame
        )
      } else {
        existingPlacement?.normalizedCenter ?? CGPoint(x: 0.5, y: 0.5)
      }
    let edge: DockScreenEdge? =
      if dock.autoHideWhenDocked,
        let currentFrame,
        let currentDisplay
      {
        DockDisplayGeometry.nearestEdge(
          of: currentFrame,
          in: currentDisplay.visibleFrame,
          orientation: dock.orientation
        )
      } else {
        dock.autoHideWhenDocked ? existingPlacement?.edge : nil
      }

    dock.displayPlacement = DockDisplayPlacement(
      displayID: displayID,
      displayName: targetDisplay.label,
      normalizedCenter: normalizedCenter,
      edge: edge
    )
    configManager.config.docks[index] = dock

    if let panel {
      placePanel(
        panel,
        using: dock,
        on: targetScreen,
        display: targetDisplay,
        isFallback: false,
        animate: true
      )
      _ = mirrorPanelPosition(panel, on: targetDisplay)
      dock = configManager.config.docks[index]
    }

    preferencesStore?.replaceDock(dock)
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func reconcileDisplayTopology() {
    TooltipManager.shared.hide()
    let docks = configManager.config.docks
    var configChanged = false

    for dock in docks {
      guard let panel = dockPanels[dock.id],
        let resolution = displayResolution(for: dock, panelFrame: panel.frameForPersistence)
      else {
        continue
      }

      placePanel(
        panel,
        using: dock,
        on: resolution.screen,
        display: resolution.display,
        isFallback: resolution.isFallback,
        animate: false
      )
      if !resolution.isFallback {
        configChanged =
          mirrorPanelPosition(
            panel,
            on: resolution.display
          ) || configChanged
      }
    }

    if configChanged {
      configManager.save()
    }
    refreshPreferencesSnapshot()
  }

  func displayResolution(
    for dock: DockConfig,
    panelFrame: CGRect
  ) -> (screen: NSScreen, display: DockDisplayDescriptor, isFallback: Bool)? {
    guard
      let resolution = DockDisplayGeometry.resolveDisplay(
        for: dock.displayPlacement,
        panelFrame: panelFrame,
        among: DockDisplayManager.connectedDisplays
      ),
      let screen = DockDisplayManager.screen(withID: resolution.display.id)
    else {
      return nil
    }
    return (screen, resolution.display, resolution.isFallback)
  }

  func placePanel(
    _ panel: DockPanel,
    using dock: DockConfig,
    on screen: NSScreen,
    display: DockDisplayDescriptor,
    isFallback: Bool,
    animate: Bool
  ) {
    panel.revealImmediately()

    var targetFrame: CGRect
    let placement = dock.displayPlacement?.respecting(
      orientation: dock.orientation,
      autoHideWhenDocked: dock.autoHideWhenDocked
    )
    if var placement {
      let preferredEdge = placement.edge
      placement.edge = nil
      targetFrame = DockDisplayGeometry.frame(
        size: panel.frame.size,
        placement: placement,
        in: display.visibleFrame
      )

      if dock.autoHideWhenDocked {
        let exposedEdges = DockDisplayGeometry.exposedEdges(
          for: targetFrame,
          on: display,
          among: DockDisplayManager.connectedDisplays
        )
        let edge =
          if let preferredEdge,
            exposedEdges.contains(preferredEdge)
          {
            preferredEdge
          } else {
            DockDisplayGeometry.preferredDockingEdge(
              of: targetFrame,
              on: display,
              among: DockDisplayManager.connectedDisplays,
              orientation: dock.orientation
            )
          }
        if let edge {
          targetFrame = DockDisplayGeometry.dockedFrame(
            targetFrame,
            at: edge,
            in: display.visibleFrame
          )
        }
      }
    } else {
      targetFrame = panel.frameForPersistence
      targetFrame.origin = dock.position
      targetFrame = DockDisplayGeometry.clamped(
        targetFrame,
        to: display.visibleFrame
      )
    }

    if dock.autoHideWhenDocked, placement == nil {
      targetFrame = frameDockedToNearestEdge(
        targetFrame,
        orientation: dock.orientation,
        on: screen
      )
    }

    panel.setFrame(targetFrame, display: true, animate: animate)
    runtimeDisplayStates[dock.id] = RuntimeDisplayState(
      effectiveDisplayID: display.id,
      isUsingFallback: isFallback
    )

    if animate {
      DispatchQueue.main.asyncAfter(
        deadline: .now() + 0.35
      ) { [weak self, weak panel] in
        guard let self, let panel else { return }
        self.updateAutoHideGeometry(for: panel, on: display)
        if dock.autoHideWhenDocked {
          panel.scheduleAutoHide()
        }
      }
    } else {
      updateAutoHideGeometry(for: panel, on: display)
      if dock.autoHideWhenDocked {
        DispatchQueue.main.asyncAfter(
          deadline: .now() + 0.12
        ) { [weak panel] in
          panel?.scheduleAutoHide()
        }
      }
    }
  }

  @discardableResult
  func mirrorPanelPosition(
    _ panel: DockPanel,
    on display: DockDisplayDescriptor
  ) -> Bool {
    guard runtimeDisplayStates[panel.dockID]?.isUsingFallback != true,
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == panel.dockID
      })
    else {
      return false
    }

    var dock = configManager.config.docks[index]
    dock.position = panel.frameForPersistence.origin
    if var placement = dock.displayPlacement {
      if placement.displayID == display.id {
        placement.displayName = display.label
        dock.displayPlacement = placement
      } else if placement.matchesDisplayName(of: display) {
        // The display came back on a different port, hub or KVM, so its CG
        // UUID changed while its label did not. Rewrite the stored UUID to the
        // display the panel is actually on, so the repair happens once instead
        // of the dock resolving by name on every launch.
        placement.displayID = display.id
        placement.displayName = display.label
        dock.displayPlacement = placement
      }
    }

    guard dock != configManager.config.docks[index] else { return false }
    configManager.config.docks[index] = dock
    preferencesStore?.replaceDock(dock)
    return true
  }

  @discardableResult
  func persistPanelPlacement(
    _ panel: DockPanel,
    userInitiated: Bool
  ) -> Bool {
    guard
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == panel.dockID
      })
    else {
      return false
    }

    let runtimeState = runtimeDisplayStates[panel.dockID]
    if runtimeState?.isUsingFallback == true, !userInitiated {
      return false
    }

    let frame = panel.frameForPersistence
    guard
      let display = DockDisplayGeometry.bestDisplay(
        for: frame,
        among: DockDisplayManager.connectedDisplays
      )
    else {
      return false
    }

    var dock = configManager.config.docks[index]
    // A stale UUID under the same label is the re-plugged-monitor case, not
    // drift onto another screen, so it falls through to the write below and
    // repoints the stored UUID at the display the dock is on.
    if let placement = dock.displayPlacement,
      !userInitiated,
      placement.displayID != display.id,
      !placement.matchesDisplayName(of: display)
    {
      return false
    }

    dock.position = frame.origin
    if dock.displayPlacement != nil {
      dock.displayPlacement = DockDisplayPlacement(
        displayID: display.id,
        displayName: display.label,
        normalizedCenter: DockDisplayGeometry.normalizedCenter(
          of: frame,
          in: display.visibleFrame
        ),
        edge: dock.autoHideWhenDocked
          ? DockDisplayGeometry.nearestEdge(
            of: frame,
            in: display.visibleFrame,
            orientation: dock.orientation
          )
          : nil
      )
    }

    guard dock != configManager.config.docks[index] else { return false }
    configManager.config.docks[index] = dock
    preferencesStore?.replaceDock(dock)
    runtimeDisplayStates[panel.dockID] = RuntimeDisplayState(
      effectiveDisplayID: display.id,
      isUsingFallback: false
    )
    return true
  }

  func effectiveScreen(for panel: DockPanel) -> NSScreen? {
    if let displayID = runtimeDisplayStates[panel.dockID]?.effectiveDisplayID,
      let screen = DockDisplayManager.screen(withID: displayID)
    {
      return screen
    }
    return DockDisplayManager.screen(containing: panel.frameForPersistence)
  }

  func updateAutoHideGeometry(
    for panel: DockPanel,
    on preferredDisplay: DockDisplayDescriptor? = nil
  ) {
    let displays = DockDisplayManager.connectedDisplays
    let display =
      preferredDisplay
      ?? DockDisplayGeometry.bestDisplay(
        for: panel.frameForPersistence,
        among: displays
      )
    guard let display else {
      panel.allowedAutoHideEdges = []
      panel.updateAutoHideEdge()
      return
    }

    panel.allowedAutoHideEdges = Set(
      DockDisplayGeometry.exposedEdges(
        for: panel.frameForPersistence,
        on: display,
        among: displays
      ).filter {
        $0.isCompatible(with: panel.dockOrientation)
      }
    )
    panel.updateAutoHideEdge()
  }

  var snapDistance: CGFloat { 15 }

  func snapFrame(
    _ frame: NSRect,
    on preferredScreen: NSScreen? = nil
  ) -> NSRect {
    guard let screen = preferredScreen ?? DockDisplayManager.screen(containing: frame) else {
      return frame
    }

    return DockDisplayGeometry.snapped(
      frame,
      to: screen.visibleFrame,
      distance: snapDistance
    )
  }

  func frameDockedToNearestEdge(
    _ frame: NSRect,
    orientation: Orientation,
    on preferredScreen: NSScreen? = nil
  ) -> NSRect {
    guard
      let screen = preferredScreen
        ?? DockDisplayManager.screen(containing: frame),
      let display = DockDisplayManager.descriptor(for: screen)
    else {
      return frame
    }

    guard
      let edge = DockDisplayGeometry.preferredDockingEdge(
        of: frame,
        on: display,
        among: DockDisplayManager.connectedDisplays,
        orientation: orientation
      )
    else {
      return DockDisplayGeometry.clamped(
        frame,
        to: display.visibleFrame
      )
    }

    return DockDisplayGeometry.dockedFrame(
      frame,
      at: edge,
      in: display.visibleFrame
    )
  }

}
