import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  @objc func rebuildMenu() {
    let performanceInterval = PerformanceTrace.begin("MenuRebuild")
    defer { PerformanceTrace.end(performanceInterval) }
    let menu = NSMenu()

    let profileMenu = NSMenu()
    for profile in configManager.config.profiles {
      let profileItem = NSMenuItem(
        title: profile.name,
        action: #selector(switchProfile(_:)),
        keyEquivalent: ""
      )
      profileItem.representedObject = profile.id
      profileItem.state = profile.id == configManager.config.activeProfileID ? .on : .off
      configureMenuShortcut(
        profileItem,
        shortcut: configManager.config.globalShortcuts.shortcut(
          forProfile: profile.id
        )
      )
      profileMenu.addItem(profileItem)
    }
    profileMenu.addItem(.separator())
    profileMenu.addItem(
      NSMenuItem(
        title: "New Profile…",
        action: #selector(createProfile),
        keyEquivalent: ""
      ))
    profileMenu.addItem(
      NSMenuItem(
        title: "Rename Current Profile…",
        action: #selector(renameCurrentProfile),
        keyEquivalent: ""
      ))
    let deleteProfileItem = NSMenuItem(
      title: "Delete Current Profile…",
      action: #selector(deleteCurrentProfile),
      keyEquivalent: ""
    )
    deleteProfileItem.isEnabled = configManager.config.profiles.count > 1
    profileMenu.addItem(deleteProfileItem)

    let profileRoot = NSMenuItem(
      title: "Profile: \(configManager.config.activeProfileName)",
      action: nil,
      keyEquivalent: ""
    )
    profileRoot.submenu = profileMenu
    menu.addItem(profileRoot)

    let toggleProfileItem = NSMenuItem(
      title: dockPanels.isEmpty ? "Show Active Profile" : "Hide Active Profile",
      action: #selector(toggleActiveProfileDocks),
      keyEquivalent: ""
    )
    configureMenuShortcut(
      toggleProfileItem,
      shortcut: configManager.config.globalShortcuts.showHideDocks
    )
    toggleProfileItem.isEnabled = !configManager.config.docks.isEmpty
    menu.addItem(toggleProfileItem)

    let quickLaunchItem = NSMenuItem(
      title: "Quick Launch…",
      action: #selector(toggleQuickLaunch),
      keyEquivalent: ""
    )
    configureMenuShortcut(
      quickLaunchItem,
      shortcut: configManager.config.globalShortcuts.quickLaunch
    )
    quickLaunchItem.isEnabled = !configManager.config.docks.isEmpty
    quickLaunchItem.target = self
    menu.addItem(quickLaunchItem)
    menu.addItem(.separator())

    let newSub = NSMenu()
    newSub.addItem(
      NSMenuItem(title: "Horizontal", action: #selector(newHorizontalDock), keyEquivalent: ""))
    newSub.addItem(
      NSMenuItem(title: "Vertical", action: #selector(newVerticalDock), keyEquivalent: ""))
    let newItem = NSMenuItem(title: "New Dock", action: nil, keyEquivalent: "n")
    newItem.submenu = newSub
    menu.addItem(newItem)

    let bringOnScreenItem = NSMenuItem(
      title: "Bring Docks On Screen",
      action: #selector(bringDocksOnScreen),
      keyEquivalent: ""
    )
    bringOnScreenItem.isEnabled = !dockPanels.isEmpty
    menu.addItem(bringOnScreenItem)

    if !configManager.config.docks.isEmpty {
      menu.addItem(.separator())
      for dock in configManager.config.docks {
        let dockMenu = NSMenu()

        let renameItem = NSMenuItem(
          title: "Rename…",
          action: #selector(renameDock(_:)),
          keyEquivalent: ""
        )
        renameItem.representedObject = dock.id
        dockMenu.addItem(renameItem)

        dockMenu.addItem(.separator())

        let autoHideItem = NSMenuItem(
          title: "Auto-Hide at Screen Edge",
          action: #selector(toggleDockAutoHide(_:)),
          keyEquivalent: ""
        )
        autoHideItem.representedObject = dock.id
        autoHideItem.state = dock.autoHideWhenDocked ? .on : .off
        dockMenu.addItem(autoHideItem)

        let dockToEdgeItem = NSMenuItem(
          title: "Dock to Nearest Screen Edge",
          action: #selector(dockToNearestEdge(_:)),
          keyEquivalent: ""
        )
        dockToEdgeItem.representedObject = dock.id
        dockToEdgeItem.isEnabled = dockPanels[dock.id] != nil
        dockMenu.addItem(dockToEdgeItem)

        let toggle = NSMenuItem(
          title: dockPanels[dock.id] != nil ? "Hide Dock" : "Show Dock",
          action: #selector(toggleDock(_:)),
          keyEquivalent: ""
        )
        toggle.representedObject = dock.id
        dockMenu.addItem(toggle)

        dockMenu.addItem(.separator())

        let iconMenu = NSMenu()

        for size in [16.0, 24.0, 32.0, 48.0, 64.0, 80.0, 96.0, 128.0] {
          let sizeItem = NSMenuItem(
            title: "\(Int(size)) px",
            action: #selector(changeIconSize(_:)),
            keyEquivalent: ""
          )

          sizeItem.state =
            dock.iconSize == size ? NSControl.StateValue.on : NSControl.StateValue.off
          sizeItem.representedObject = IconSizeSelection(
            dockID: dock.id,
            size: size
          )

          iconMenu.addItem(sizeItem)
        }

        let iconItem = NSMenuItem(title: "Icon Size", action: nil, keyEquivalent: "")
        iconItem.submenu = iconMenu
        dockMenu.addItem(iconItem)
        let root = NSMenuItem(title: dock.name, action: nil, keyEquivalent: "")
        root.submenu = dockMenu

        menu.addItem(root)
      }
    }

    let dockRemoveSub = NSMenu()
    for dock in configManager.config.docks {
      let item = NSMenuItem(title: dock.name, action: #selector(deleteDock(_:)), keyEquivalent: "")
      item.representedObject = dock.id
      dockRemoveSub.addItem(item)
    }
    let removeItem = NSMenuItem(title: "Delete Dock", action: nil, keyEquivalent: "")
    removeItem.submenu = dockRemoveSub
    removeItem.isEnabled = !configManager.config.docks.isEmpty
    menu.addItem(removeItem)

    menu.addItem(.separator())
    let welcomeItem = NSMenuItem(
      title: "Welcome to FreeDock…",
      action: #selector(showOnboarding),
      keyEquivalent: ""
    )
    welcomeItem.target = self
    menu.addItem(welcomeItem)
    let supportItem = NSMenuItem(
      title: "Support FreeDock…",
      action: #selector(openSupportPage),
      keyEquivalent: ""
    )
    supportItem.target = self
    menu.addItem(supportItem)
    // macOS 13 renamed this item: the window is "FreeDock Settings", so the
    // command is "Settings…" rather than the older "Preferences…".
    let preferencesItem = NSMenuItem(
      title: "Settings…",
      action: #selector(showPreferences),
      keyEquivalent: ","
    )
    preferencesItem.keyEquivalentModifierMask = [.command]
    preferencesItem.target = self
    menu.addItem(preferencesItem)

    let undoTitle =
      actionUndoManager.canUndo
      ? "Undo \(actionUndoManager.undoActionName)"
      : "Undo"
    let undoItem = NSMenuItem(
      title: undoTitle,
      action: #selector(performUndo),
      keyEquivalent: "z"
    )
    undoItem.keyEquivalentModifierMask = [.command]
    undoItem.isEnabled = actionUndoManager.canUndo
    undoItem.target = self
    menu.addItem(undoItem)

    let redoItem = NSMenuItem(
      title: actionUndoManager.canRedo ? "Redo \(actionUndoManager.redoActionName)" : "Redo",
      action: #selector(performRedo), keyEquivalent: "z")
    redoItem.keyEquivalentModifierMask = [.command, .shift]
    redoItem.isEnabled = actionUndoManager.canRedo
    redoItem.target = self
    menu.addItem(redoItem)

    menu.addItem(.separator())
    let lockItem = NSMenuItem(
      title: "Lock Dock Positions", action: #selector(toggleLockPositions), keyEquivalent: "l")
    lockItem.state = _lockPositions ? .on : .off
    menu.addItem(lockItem)
    menu.addItem(.separator())
    menu.addItem(
      NSMenuItem(
        title: "Quit FreeDock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    statusItem?.menu = menu
    RunningAppMonitor.shared.tracksRecentApplications = configManager.config.docks.contains {
      $0.showDynamicApplications
    }
    configureGlobalShortcutsIfNeeded()
    refreshPreferencesSnapshot()
  }

  func configureMenuShortcut(
    _ item: NSMenuItem,
    shortcut: GlobalShortcut?
  ) {
    guard let shortcut,
      let keyName = GlobalShortcut.keyName(for: shortcut.keyCode),
      let keyEquivalent = menuKeyEquivalent(for: keyName)
    else { return }

    item.keyEquivalent = keyEquivalent
    var modifiers: NSEvent.ModifierFlags = []
    if shortcut.modifiers & UInt32(cmdKey) != 0 {
      modifiers.insert(.command)
    }
    if shortcut.modifiers & UInt32(optionKey) != 0 {
      modifiers.insert(.option)
    }
    if shortcut.modifiers & UInt32(controlKey) != 0 {
      modifiers.insert(.control)
    }
    if shortcut.modifiers & UInt32(shiftKey) != 0 {
      modifiers.insert(.shift)
    }
    item.keyEquivalentModifierMask = modifiers
  }

  func menuKeyEquivalent(for keyName: String) -> String? {
    if keyName.count == 1 {
      return keyName.lowercased()
    }
    if keyName.hasPrefix("F"),
      let number = Int(keyName.dropFirst()),
      (1...12).contains(number),
      let scalar = UnicodeScalar(0xF704 + number - 1)
    {
      return String(Character(scalar))
    }

    let specialKeys: [String: UInt32] = [
      "Space": 0x20,
      "Return": 0x0D,
      "Tab": 0x09,
      "Delete": 0x08,
      "Forward Delete": 0xF728,
      "Escape": 0x1B,
      "←": 0xF702,
      "→": 0xF703,
      "↑": 0xF700,
      "↓": 0xF701,
      "Home": 0xF729,
      "End": 0xF72B,
      "Page Up": 0xF72C,
      "Page Down": 0xF72D,
    ]
    guard let value = specialKeys[keyName],
      let scalar = UnicodeScalar(value)
    else { return nil }
    return String(Character(scalar))
  }

  /// Escape hatch for a dock that ended up off-screen (bad persisted frame,
  /// display change, drag past an edge): pull every panel back into view.
  @objc func bringDocksOnScreen() {
    for panel in dockPanels.values {
      panel.clampToVisibleFrame()
      // The clamp is only a fix if it survives relaunch, and the auto-hide edges
      // were computed for the display the panel was previously on.
      updateAutoHideGeometry(for: panel)
      _ = persistPanelPlacement(panel, userInitiated: true)
    }
    configManager.save()
  }
}
