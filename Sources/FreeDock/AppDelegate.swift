import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
  var statusItem: NSStatusItem?
  var dockPanels: [UUID: DockPanel] = [:]
  let shortcutManager = GlobalShortcutManager()
  let actionUndoManager = UndoManager()
  let configManager = ConfigManager(
    configPath: FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent(".config/freedock.json")
  )
  let itemDragCoordinator = DockItemDragCoordinator()
  var _lockPositions = false
  var dockStates: [UUID: DockState] = [:]
  var preferencesStore: DockPreferencesStore?
  var preferencesWindowController: PreferencesWindowController?
  var onboardingWindowController: OnboardingWindowController?
  var menuRefreshWorkItem: DispatchWorkItem?
  var dockResizeWorkItems: [UUID: DispatchWorkItem] = [:]
  var liveDockResizeWorkItems: [UUID: DispatchWorkItem] = [:]
  var dockResizeFinishWorkItems: [UUID: DispatchWorkItem] = [:]
  var activeDockResizeIDs: Set<UUID> = []
  var pendingAutoHideUpdates: [UUID: (enabled: Bool, orientation: Orientation)] = [:]
  var screenParametersWorkItem: DispatchWorkItem?
  var registeredShortcutSettings: GlobalShortcutSettings?
  /// The settings the last registration attempt ran for. Kept separately from
  /// `registeredShortcutSettings` (which stays nil when any chord was refused):
  /// a failed attempt must be retried only when the settings change or after
  /// shortcut recording ends — never on an unrelated menu rebuild, because
  /// `rebuildMenu()` runs configureGlobalShortcutsIfNeeded() every time.
  var attemptedShortcutSettings: GlobalShortcutSettings?
  var shortcutRegistrationWarnings: [String: String] = [:]
  var observesProfileAutomation = false
  var displayAutomationFallback: (profileID: UUID, triggeredProfileID: UUID)?
  var isActivatingDisplayAutomation = false
  /// Display ids seen at the last topology change. `applicationDidChangeScreenParameters`
  /// also fires for resolution, scaling and arrangement changes; only a real
  /// connect/disconnect may fire the display automation rules.
  var lastConnectedDisplayIDs: Set<String> = []
  var runtimeDisplayStates: [UUID: RuntimeDisplayState] = [:]
  var folderStackController: FolderStackPanelController?
  let windowPreviewController =
    WindowPreviewPanelController()
  var quickLaunchSession: QuickLaunchSession?
  var quickLaunchResizeWorkItem: DispatchWorkItem?
  var hideRestoredDocksAfterFolderStack = false
  var itemDragInteractionTokens: [UUID: UUID] = [:]
  static let onboardingCompletionKey =
    "FreeDockHasCompletedOnboardingV1"

  struct QuickLaunchSession {
    let dockID: UUID
    let interactionToken: UUID
    let restingFrame: NSRect
    let previousApplication: NSRunningApplication?
    let restoredHiddenProfile: Bool
  }

  struct RuntimeDisplayState {
    var effectiveDisplayID: UUID?
    var isUsingFallback: Bool
  }

  struct IconSizeSelection {
    let dockID: UUID
    let size: Double
  }

  struct ApplicationFileOpenRequest {
    let applicationURL: URL
    let fileURLs: [URL]
    let applicationName: String
  }

  enum ApplicationFileOpenPreparation {
    case ready(ApplicationFileOpenRequest)
    case rejected(title: String, message: String)
  }

  func applicationDidFinishLaunching(_: Notification) {
    _lockPositions = configManager.config.lockPositions
    let shouldPresentOnboarding = OnboardingLaunchPolicy.shouldPresent(
      loadedConfigurationFromDisk: configManager.loadedFromDisk,
      hasCompletedOnboarding: UserDefaults.standard.bool(
        forKey: Self.onboardingCompletionKey
      )
    )
    itemDragCoordinator.onSessionBegan = { [weak self] _ in
      self?.beginDockItemDragInteraction()
    }
    itemDragCoordinator.onSessionEnded = { [weak self] _ in
      self?.endDockItemDragInteraction()
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(shortcutsResumedAfterRecording),
      name: GlobalShortcutManager.recordingEnded,
      object: nil
    )

    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let image = NSImage(
      systemSymbolName: "square.grid.3x3", accessibilityDescription: "FreeDock")
    {
      statusItem?.button?.image = image
    } else {
      statusItem?.button?.title = "FD"
    }

    if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
      let icon = NSImage(contentsOf: iconURL)
    {
      NSApp.applicationIconImage = icon
    }

    configureRecentApplicationTracking()
    configureProfileAutomation()

    let recoverySource = configManager.loadSource
    if case .backup = recoverySource {
      configManager.saveNow()
    }

    restoreDocks()
    if !configManager.loadedFromDisk, configManager.config.docks.isEmpty {
      createInitialSeededDock()
    }
    rebuildMenu()
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.lastConnectedDisplayIDs = Set(
        DockDisplayManager.connectedDisplays.map { $0.id.uuidString })
      self.evaluateConnectedDisplayAutomation()
    }
    NSApp.activate(ignoringOtherApps: true)
    if shouldPresentOnboarding {
      DispatchQueue.main.async { [weak self] in
        self?.presentOnboarding()
      }
    } else if case .backup(let generation) = recoverySource {
      DispatchQueue.main.async { [weak self] in
        self?.showAutomaticRecoveryNotice(generation: generation)
      }
    }
  }

  func applicationWillTerminate(_: Notification) {
    screenParametersWorkItem?.cancel()
    itemDragCoordinator.cancel()
    windowPreviewController.close(resetNativeController: true)
    endQuickLaunch(reactivatePreviousApplication: false)
    closeFolderStack()
    saveAllPositions()
    configManager.saveImmediately()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }

  func applicationDidBecomeActive(_: Notification) {
    windowPreviewController.reconcilePermissions()
    preferencesStore?.refreshPermissions()
  }

  func applicationDidChangeScreenParameters(_: Notification) {
    windowPreviewController.close(resetNativeController: false)
    endQuickLaunch(reactivatePreviousApplication: false)
    closeFolderStack()
    for panel in dockPanels.values {
      panel.revealImmediately()
    }
    screenParametersWorkItem?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.reconcileDisplayTopology()
      let connected = Set(
        DockDisplayManager.connectedDisplays.map { $0.id.uuidString })
      guard connected != self.lastConnectedDisplayIDs else { return }
      self.lastConnectedDisplayIDs = connected
      self.evaluateConnectedDisplayAutomation()
    }
    screenParametersWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
  }

  @objc func showOnboarding() {
    presentOnboarding()
  }

  @objc func openSupportPage() {
    guard
      let url = URL(
        string: "https://www.buymeacoffee.com/thksalot"
      )
    else { return }
    NSWorkspace.shared.open(url)
  }

  @objc func performUndo() {
    actionUndoManager.undo()
    rebuildMenu()
  }

  @objc func undo(_ sender: Any?) { performUndo() }

  @objc func redo(_ sender: Any?) { performRedo() }

  @objc func performRedo() {
    actionUndoManager.redo()
    rebuildMenu()
  }

  func registerUndo(
    _ actionName: String,
    action: @escaping @MainActor @Sendable (AppDelegate) -> Void
  ) {
    actionUndoManager.registerUndo(withTarget: self) { target in
      MainActor.assumeIsolated {
        let inverse = target.configManager.config
        target.actionUndoManager.disableUndoRegistration()
        action(target)
        target.actionUndoManager.enableUndoRegistration()
        target.registerConfigRestore(actionName, snapshot: inverse)
      }
    }
    actionUndoManager.setActionName(actionName)
  }

  private func registerConfigRestore(_ name: String, snapshot: AppConfig) {
    actionUndoManager.registerUndo(withTarget: self) { target in
      MainActor.assumeIsolated {
        let inverse = target.configManager.config
        target.closeAllDockPanels()
        target.configManager.config = snapshot
        target.configureRecentApplicationTracking()
        target.restoreDocks()
        target.configManager.save()
        target.rebuildMenu()
        target.registerConfigRestore(name, snapshot: inverse)
      }
    }
    actionUndoManager.setActionName(name)
  }

  func presentOnboarding() {
    if let onboardingWindowController {
      onboardingWindowController.show()
      return
    }
    let controller = OnboardingWindowController(
      requestAccessibility: { [weak self] in
        guard let self else { return false }
        return self.windowPreviewController.requestAccessibilityAccess()
          || self.windowPreviewController.isAccessibilityTrusted
      },
      requestScreenRecording: { [weak self] in
        guard let self else { return false }
        return self.windowPreviewController.requestScreenCaptureAccess()
          || self.windowPreviewController.isScreenCaptureTrusted
      },
      accessibilityStatus: { [weak self] in
        self?.windowPreviewController.isAccessibilityTrusted ?? false
      },
      screenRecordingStatus: { [weak self] in
        self?.windowPreviewController.isScreenCaptureTrusted ?? false
      },
      onFinish: { [weak self] openPreferences in
        self?.finishOnboarding(openPreferences: openPreferences)
      },
      onClosed: { [weak self] in
        self?.markOnboardingCompleted()
        self?.onboardingWindowController = nil
      }
    )
    onboardingWindowController = controller
    controller.show()
  }

  func finishOnboarding(openPreferences: Bool) {
    markOnboardingCompleted()
    let controller = onboardingWindowController
    onboardingWindowController = nil
    controller?.close()
    if openPreferences {
      showPreferences()
    }
  }

  func markOnboardingCompleted() {
    UserDefaults.standard.set(
      true,
      forKey: Self.onboardingCompletionKey
    )
  }

  @objc func showPreferences() {
    if preferencesStore == nil {
      let store = DockPreferencesStore(
        profiles: configManager.config.profiles,
        activeProfileID: configManager.config.activeProfileID,
        displays: DockDisplayManager.connectedDisplays,
        globalShortcuts: configManager.config.globalShortcuts,
        themes: configManager.config.themes,
        onChange: { [weak self] dockID, change in
          self?.applyDockPreference(change, to: dockID)
        },
        onManagementAction: { [weak self] action in
          self?.handleDockManagementAction(action)
        },
        permissionSnapshot: { [weak self] in
          guard let self else { return .checking }
          return PreferencesPermissionSnapshot(
            accessibilityGranted:
              self.windowPreviewController
              .isAccessibilityTrusted,
            screenRecordingGranted:
              self.windowPreviewController
              .isScreenCaptureTrusted
          )
        },
        onPermissionAction: { [weak self] permission in
          self?.handlePermissionAction(permission)
        },
        onOpenPermissionSettings: {
          [weak self] permission in
          self?.openPermissionSettings(permission)
        },
        launchAtLoginSnapshot: {
          LaunchAtLoginController.state
        },
        onLaunchAtLoginChange: { enabled in
          LaunchAtLoginController.setEnabled(enabled)
        },
        onOpenLoginItemsSettings: {
          LaunchAtLoginController.openSystemSettings()
        },
        onGlobalShortcutsChange: { [weak self] settings in
          self?.applyGlobalShortcuts(settings)
        }
      )
      preferencesStore = store
      preferencesWindowController = PreferencesWindowController(store: store)
    }

    refreshPreferencesSnapshot()
    preferencesWindowController?.show()
  }

  func refreshPreferencesSnapshot() {
    preferencesStore?.setShortcutRegistrationWarnings(shortcutRegistrationWarnings)
    preferencesStore?.reload(
      profiles: configManager.config.profiles,
      activeProfileID: configManager.config.activeProfileID,
      displays: DockDisplayManager.connectedDisplays,
      globalShortcuts: configManager.config.globalShortcuts,
      themes: configManager.config.themes
    )
    preferencesStore?.refreshPermissions()
    preferencesStore?.refreshLaunchAtLogin()
  }

  func handlePermissionAction(
    _ permission: PreferencesPermissionKind
  ) {
    switch permission {
    case .accessibility:
      if windowPreviewController.isAccessibilityTrusted {
        openPermissionSettings(permission)
      } else {
        windowPreviewController.requestAccessibilityAccess()
      }
    case .screenRecording:
      if windowPreviewController.isScreenCaptureTrusted {
        openPermissionSettings(permission)
      } else {
        windowPreviewController.requestScreenCaptureAccess()
      }
    }

    preferencesStore?.refreshPermissions()
  }

  func openPermissionSettings(
    _ permission: PreferencesPermissionKind
  ) {
    let privacyAnchor: String
    switch permission {
    case .accessibility:
      privacyAnchor = "Privacy_Accessibility"
    case .screenRecording:
      privacyAnchor = "Privacy_ScreenCapture"
    }

    let workspace = NSWorkspace.shared
    if let privacyURL = URL(
      string:
        "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)"
    ),
      workspace.open(privacyURL)
    {
      return
    }

    if let settingsURL = workspace.urlForApplication(
      withBundleIdentifier: "com.apple.systempreferences"
    ),
      workspace.open(settingsURL)
    {
      return
    }

    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.messageText = "Open Privacy Settings"
    alert.informativeText = """
      Open System Settings → Privacy & Security and select \(permission.title). On macOS 12, open System Preferences → Security & Privacy → Privacy.
      """
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func handleDockManagementAction(_ action: DockManagementAction) {
    switch action {
    case .undo:
      performUndo()
    case .exportConfiguration:
      exportConfiguration()
    case .importConfiguration:
      importConfiguration()
    case .restoreLastWorkingConfiguration:
      confirmAndRestoreLastWorkingConfiguration()
    case .exportActiveProfile:
      exportActiveProfile()
    case .importProfile:
      importProfile()
    case .activateProfile(let profileID):
      activateProfile(profileID)
    case .addProfileApplicationAutomation(let profileID):
      chooseProfileAutomationApplication(for: profileID)
    case .addProfileDisplayAutomation(let profileID, let displayID):
      addProfileDisplayAutomation(displayID, to: profileID)
    case .setProfileAutomationEnabled(let profileID, let ruleID, let enabled):
      setProfileAutomationEnabled(
        enabled,
        profileID: profileID,
        ruleID: ruleID
      )
    case .deleteProfileAutomation(let profileID, let ruleID):
      deleteProfileAutomation(profileID: profileID, ruleID: ruleID)
    case .createProfile:
      createProfile()
    case .renameActiveProfile:
      renameCurrentProfile()
    case .deleteActiveProfile:
      deleteCurrentProfile()
    case .createDock(let orientation):
      createDock(orientation: orientation)
    case .renameDock(let dockID):
      promptToRenameDock(dockID)
    case .duplicateDock(let dockID):
      duplicateDock(dockID)
    case .deleteDock(let dockID):
      confirmAndDeleteDock(dockID)
    case .setDockDisplay(let dockID, let displayID):
      setPreferredDisplay(displayID, for: dockID)
    case .addDockItems(let dockID):
      chooseDockItems(for: dockID)
    case .addSmartStack(let dockID, let source):
      addSmartStack(source, to: dockID)
    case .addTrash(let dockID):
      addTrash(to: dockID)
    case .clearRecentFiles:
      confirmAndClearRecentFiles()
    case .importSystemDockApps(let dockID):
      confirmAndImportSystemDockApps(into: dockID)
    case .importSystemDockFolders(let dockID):
      do {
        let urls = try SystemDockImporter.loadPinnedFolders()
        guard let dock = configManager.config.docks.first(where: { $0.id == dockID }) else {
          return
        }
        let plan = DockItemPlanner.planAdding(urls: urls, to: dock.items)
        replaceDockItems(plan.items, for: dockID)
      } catch { showConfigurationFileError(title: "Couldn’t Import Dock Folders", error: error) }
    case .replaceItems(let dockID, let items):
      if let previous = configManager.config.docks.first(where: { $0.id == dockID })?.items {
        if Set(previous.map(\.id)).isSubset(of: Set(items.map(\.id))) {
          registerUndo("Edit Dock Items") { target in target.replaceDockItems(previous, for: dockID)
          }
        }
        replaceDockItems(items, for: dockID)
      }
      return
    case .resetDockSettings(let dockID):
      confirmAndResetDockSettings(dockID)
    case .copyDockSettingsToAll(let dockID):
      confirmAndCopyDockSettingsToAll(dockID)
    case .saveDockTheme(let dockID):
      promptToSaveDockTheme(from: dockID)
    case .applyDockTheme(let themeID, let dockID):
      applyDockTheme(themeID, to: dockID)
    case .deleteDockTheme(let themeID):
      confirmAndDeleteDockTheme(themeID)
    }

    DispatchQueue.main.async { [weak self] in
      self?.preferencesWindowController?.show()
    }
  }

  func confirmAndEmptyTrash() {
    guard !TrashMonitor.shared.isEmpty else { return }
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Empty Trash?"
    alert.informativeText =
      "Items in Trash will be permanently deleted. This action cannot be undone."
    alert.addButton(withTitle: "Cancel")
    let emptyButton = alert.addButton(withTitle: "Empty Trash")
    emptyButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    Task { @MainActor in
      let messages = await Task.detached(priority: .utility) {
        TrashController.emptyTrash().map(\.localizedDescription)
      }.value
      TrashMonitor.shared.refresh()
      guard let first = messages.first else { return }
      showTrashError(
        title: messages.count == 1
          ? "An Item Couldn’t Be Deleted"
          : "Some Items Couldn’t Be Deleted",
        message: first
      )
    }
  }

  func showTrashError(title: String, error: Error) {
    showTrashError(title: title, message: error.localizedDescription)
  }

  func showTrashError(title: String, message: String) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func configureRecentApplicationTracking() {
    RunningAppMonitor.shared.tracksRecentApplications = configManager.config.docks.contains {
      $0.showDynamicApplications
    }
    RunningAppMonitor.shared.configureRecentApplications(
      configManager.config.recentApplications
    ) { [weak self] records in
      guard let self else { return }
      self.configManager.config.recentApplications = records
      self.configManager.saveHistory()
    }
  }

  func scheduleMenuRefresh() {
    menuRefreshWorkItem?.cancel()
    let work = DispatchWorkItem { [weak self] in
      self?.rebuildMenu()
    }
    menuRefreshWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
  }

  @objc func toggleActiveProfileDocks() {
    if dockPanels.isEmpty {
      restoreDocks()
    } else {
      saveAllPositions()
      closeAllDockPanels()
    }
    configManager.save()
    rebuildMenu()
  }

  @discardableResult
  func configureGlobalShortcutsIfNeeded() -> Bool {
    let settings = configManager.config.globalShortcuts
    if attemptedShortcutSettings == settings {
      return registeredShortcutSettings == settings
    }
    attemptedShortcutSettings = settings
    shortcutManager.reset()
    registeredShortcutSettings = nil
    shortcutRegistrationWarnings = [:]
    let showHide = settings.showHideDocks
    let didRegisterShowHide = shortcutManager.register(
      id: ShortcutRegistrationID.showHide,
      keyCode: showHide.keyCode,
      modifiers: showHide.modifiers
    ) { [weak self] in
      self?.toggleActiveProfileDocks()
    }
    let quickLaunch = settings.quickLaunch
    let didRegisterQuickLaunch = shortcutManager.register(
      id: ShortcutRegistrationID.quickLaunch,
      keyCode: quickLaunch.keyCode,
      modifiers: quickLaunch.modifiers
    ) { [weak self] in
      self?.toggleQuickLaunch()
    }
    let warning = "Unavailable. macOS or another app may already use this shortcut."
    if !didRegisterShowHide {
      shortcutRegistrationWarnings[GlobalShortcutAction.showHideDocks.title] = warning
    }
    if !didRegisterQuickLaunch {
      shortcutRegistrationWarnings[GlobalShortcutAction.quickLaunch.title] = warning
      NSLog("FreeDock could not register the configured global Quick Launch shortcut.")
    }

    var didRegisterProfiles = true
    for (index, profile) in configManager.config.profiles.enumerated() {
      guard let shortcut = settings.shortcut(forProfile: profile.id) else {
        continue
      }
      let registered = shortcutManager.register(
        id: ShortcutRegistrationID.profile(index),
        keyCode: shortcut.keyCode,
        modifiers: shortcut.modifiers
      ) { [weak self] in
        self?.activateProfile(profile.id)
      }
      didRegisterProfiles = didRegisterProfiles && registered
      if !registered {
        shortcutRegistrationWarnings[profile.id.uuidString] = warning
      }
    }
    let didRegister =
      didRegisterShowHide && didRegisterQuickLaunch
      && didRegisterProfiles
    if didRegister {
      registeredShortcutSettings = settings
    }
    return didRegister
  }

  /// Shortcut recording suspends the manager, so every `register` during a
  /// capture reports success without touching the hot-key table — the real
  /// attempt happens when recording ends and its result used to be discarded.
  /// Re-running configuration after the resume replaces that claim with the
  /// truth, which is what fills the "already in use" warning.
  @objc private func shortcutsResumedAfterRecording() {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.attemptedShortcutSettings = nil
      _ = self.configureGlobalShortcutsIfNeeded()
      self.refreshPreferencesSnapshot()
    }
  }

  func applyGlobalShortcuts(
    _ settings: GlobalShortcutSettings
  ) -> String? {
    var settings = settings
    settings.reconcileProfiles(configManager.config.profiles)
    if let error = settings.validationError() {
      return error
    }

    let previous = configManager.config.globalShortcuts
    configManager.config.globalShortcuts = settings
    guard configureGlobalShortcutsIfNeeded() else {
      configManager.config.globalShortcuts = previous
      configureGlobalShortcutsIfNeeded()
      return "macOS could not register that shortcut. It may already be used by another app."
    }

    configManager.save()
    rebuildMenu()
    return nil
  }

  @objc func newHorizontalDock() {
    createDock(orientation: .horizontal)
  }

  @objc func newVerticalDock() {
    createDock(orientation: .vertical)
  }

  var defaultDockPlacement:
    (
      position: CGPoint,
      displayPlacement: DockDisplayPlacement?
    )
  {
    let mouseLocation = NSEvent.mouseLocation
    let screen =
      NSScreen.screens.first(where: {
        $0.frame.contains(mouseLocation)
      }) ?? DockDisplayManager.primaryScreen
    let visibleFrame =
      screen?.visibleFrame
      ?? NSRect(x: 100, y: 100, width: 1200, height: 800)
    let position = CGPoint(
      x: visibleFrame.midX - 150,
      y: visibleFrame.midY - 30
    )
    let displayPlacement =
      screen
      .flatMap(DockDisplayManager.descriptor(for:))
      .map {
        DockDisplayPlacement(
          displayID: $0.id,
          displayName: $0.label
        )
      }
    return (position, displayPlacement)
  }

  func createDock(orientation: Orientation) {
    let placement = defaultDockPlacement
    let dock = DockConfig(
      name: suggestedDockName(),
      position: placement.position,
      displayPlacement: placement.displayPlacement,
      orientation: orientation
    )
    configManager.config.docks.append(dock)
    showDock(dock)
    configManager.save()
    rebuildMenu()
    preferencesStore?.selectedDockID = dock.id
  }

  func suggestedDockName() -> String {
    let existing = Set(configManager.config.docks.map { $0.name.lowercased() })
    var number = 1
    var candidate = "Dock \(number)"

    while existing.contains(candidate.lowercased()) {
      number += 1
      candidate = "Dock \(number)"
    }
    return candidate
  }

  func suggestedDuplicateName(for sourceName: String) -> String {
    let existing = Set(configManager.config.docks.map { $0.name.lowercased() })
    let base = "\(sourceName) Copy"
    var candidate = base
    var number = 2

    while existing.contains(candidate.lowercased()) {
      candidate = "\(base) \(number)"
      number += 1
    }
    return candidate
  }

  func createInitialSeededDock() {
    let placement = defaultDockPlacement
    let dock = DockConfig(
      name: "Dock 1",
      position: placement.position,
      displayPlacement: placement.displayPlacement,
      orientation: .horizontal,
      items: seededDockItems()
    )
    configManager.config.docks.append(dock)
    showDock(dock)
    configManager.save()
    rebuildMenu()
  }

  func seededDockItems() -> [DockItem] {
    [
      "/Applications/Safari.app",
      "/Applications/Google Chrome.app",
      "/Applications/Calculator.app",
      "/Applications/Notes.app",
      "/System/Applications/Utilities/Terminal.app",
    ]
    .filter { FileManager.default.fileExists(atPath: $0) }
    .prefix(4)
    .map { path in DockItem(appPath: path, label: AppInfo.resolve(from: path).displayName) }
  }

  @objc func toggleDock(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? UUID else { return }
    if let panel = dockPanels[id] {
      endQuickLaunch(
        ifDockID: id,
        reactivatePreviousApplication: false
      )
      closeFolderStack(for: id)
      cancelDockResizeWork(for: id)
      pendingAutoHideUpdates.removeValue(forKey: id)
      // A destroyed panel must not leave its window preview, its event monitors
      // or a `.presented` hover session behind.
      windowPreviewController.close(resetNativeController: true)
      panel.tearDown()
      dockPanels.removeValue(forKey: id)
      dockStates.removeValue(forKey: id)
      runtimeDisplayStates.removeValue(forKey: id)
    } else if let config = configManager.config.docks.first(where: { $0.id == id }) {
      showDock(config)
    }
    rebuildMenu()
  }

  @objc func deleteDock(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? UUID else { return }
    confirmAndDeleteDock(id)
  }

  func confirmAndDeleteDock(_ id: UUID) {
    guard
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == id
      })
    else { return }
    let dock = configManager.config.docks[index]

    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Delete “\(dock.name)”?"
    alert.informativeText =
      "This removes the dock from the current profile. The pinned applications, files, and folders themselves will not be deleted."
    alert.addButton(withTitle: "Cancel")
    let deleteButton = alert.addButton(withTitle: "Delete")
    deleteButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let profileID = configManager.config.activeProfileID
    registerUndo("Delete Dock") { target in
      target.restoreDeletedDock(
        dock,
        at: index,
        in: profileID
      )
    }
    performDeleteDock(id)
  }

  func restoreDeletedDock(
    _ dock: DockConfig,
    at requestedIndex: Int,
    in profileID: UUID
  ) {
    guard
      let profileIndex = configManager.config.profiles.firstIndex(where: {
        $0.id == profileID
      }),
      !configManager.config.profiles[profileIndex].docks.contains(where: {
        $0.id == dock.id
      })
    else { return }
    let index = min(requestedIndex, configManager.config.profiles[profileIndex].docks.count)
    configManager.config.profiles[profileIndex].docks.insert(dock, at: index)
    if profileID == configManager.config.activeProfileID {
      showDock(dock)
    }
    configManager.save()
    rebuildMenu()
  }

  func performDeleteDock(_ id: UUID) {
    endQuickLaunch(
      ifDockID: id,
      reactivatePreviousApplication: false
    )
    closeFolderStack(for: id)
    cancelDockResizeWork(for: id)
    pendingAutoHideUpdates.removeValue(forKey: id)
    // A destroyed panel must not leave its window preview, its event monitors
    // or a `.presented` hover session behind.
    windowPreviewController.close(resetNativeController: true)
    dockPanels[id]?.tearDown()
    dockPanels.removeValue(forKey: id)
    dockStates.removeValue(forKey: id)
    runtimeDisplayStates.removeValue(forKey: id)
    configManager.config.docks.removeAll(where: { $0.id == id })
    configManager.save()
    rebuildMenu()
  }

  @objc func toggleLockPositions() {
    _lockPositions.toggle()
    configManager.config.lockPositions = _lockPositions
    for panel in dockPanels.values {
      panel.setPositionLocked(_lockPositions)
    }
    configManager.save()
    rebuildMenu()
  }

  @objc func toggleDockAutoHide(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? UUID,
      let dock = configManager.config.docks.first(where: { $0.id == id })
    else { return }

    applyDockPreference(
      .autoHideWhenDocked(!dock.autoHideWhenDocked),
      to: id
    )
  }

  @objc func dockToNearestEdge(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? UUID else { return }
    dockPanelToNearestEdge(id)
  }

  func dockPanelToNearestEdge(_ id: UUID) {
    guard let index = configManager.config.docks.firstIndex(where: { $0.id == id }),
      let panel = dockPanels[id]
    else { return }

    panel.revealImmediately()
    let screen = effectiveScreen(for: panel)
    let dockedFrame = frameDockedToNearestEdge(
      panel.frameForPersistence,
      orientation: configManager.config.docks[index].orientation,
      on: screen
    )
    panel.setFrame(dockedFrame, display: true, animate: true)

    // Persist after the animation settles. Reading `frameForPersistence` in the
    // same turn as an animated `setFrame` stores the pre-move origin, so the dock
    // would reopen where it was before the command that moved it.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
      [weak self, weak panel] in
      guard let self, let panel else { return }
      self.updateAutoHideGeometry(for: panel)
      _ = self.persistPanelPlacement(panel, userInitiated: false)
      self.configManager.save()
      self.refreshPreferencesSnapshot()
      panel.scheduleAutoHide()
    }
  }

  @objc func renameDock(_ sender: NSMenuItem) {
    guard let id = sender.representedObject as? UUID else { return }
    promptToRenameDock(id)
  }

  func promptToRenameDock(_ id: UUID) {
    guard let idx = configManager.config.docks.firstIndex(where: { $0.id == id }) else { return }
    var proposedValue = configManager.config.docks[idx].name

    while true {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.messageText = "Rename Dock"
      alert.informativeText = "Enter a new name for the dock:"

      let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
      field.stringValue = proposedValue
      field.selectText(nil)
      alert.accessoryView = field

      alert.addButton(withTitle: "Save")
      alert.addButton(withTitle: "Cancel")
      guard alert.runModal() == .alertFirstButtonReturn else { return }

      proposedValue = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
      if proposedValue.isEmpty {
        showDockNameError("Dock names cannot be empty.")
        continue
      }

      let isDuplicate = configManager.config.docks.contains {
        $0.id != id
          && $0.name.compare(
            proposedValue,
            options: [.caseInsensitive, .diacriticInsensitive]
          ) == .orderedSame
      }
      if isDuplicate {
        showDockNameError("A dock named “\(proposedValue)” already exists in this profile.")
        continue
      }

      guard let currentIndex = configManager.config.docks.firstIndex(where: { $0.id == id }) else {
        return
      }
      configManager.config.docks[currentIndex].name = proposedValue
      dockStates[id]?.name = proposedValue
      configManager.save()
      rebuildMenu()
      return
    }
  }

  func showDockNameError(_ message: String) {
    let alert = NSAlert()
    alert.alertStyle = .informational
    alert.messageText = "Choose Another Dock Name"
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  func duplicateDock(_ id: UUID) {
    saveAllPositions()
    guard let sourceIndex = configManager.config.docks.firstIndex(where: { $0.id == id }) else {
      return
    }
    let source = configManager.config.docks[sourceIndex]

    var duplicatedPosition = source.position
    if source.orientation == .horizontal {
      duplicatedPosition.x += 32
    } else {
      duplicatedPosition.y -= 32
    }

    var duplicate = source.duplicated(
      name: suggestedDuplicateName(for: source.name),
      position: duplicatedPosition
    )
    if let placement = duplicate.displayPlacement,
      let resolution = DockDisplayGeometry.resolveDisplay(
        for: placement,
        panelFrame: dockPanels[id]?.frameForPersistence
          ?? CGRect(origin: source.position, size: .zero),
        among: DockDisplayManager.connectedDisplays
      )
    {
      let delta =
        source.orientation == .horizontal
        ? CGPoint(x: 32, y: 0)
        : CGPoint(x: 0, y: -32)
      duplicate.displayPlacement = DockDisplayGeometry.offset(
        placement,
        by: delta,
        in: resolution.display.visibleFrame
      )
    }

    configManager.config.docks.insert(duplicate, at: sourceIndex + 1)
    showDock(duplicate)
    configManager.save()
    rebuildMenu()
    preferencesStore?.selectedDockID = duplicate.id
  }

}

extension AppDelegate: DockPanelDelegate {
  var lockPositions: Bool {
    get { _lockPositions }
    set { _lockPositions = newValue }
  }

  func dockPanelDidMove(_ panel: DockPanel) {
    windowPreviewController.close(
      forDockID: panel.dockID,
      resetNativeController: false
    )
    closeFolderStack(for: panel.dockID)
    let screen = DockDisplayManager.screen(containing: panel.frame)
    let snapped =
      panel.autoHideWhenDocked
      ? frameDockedToNearestEdge(
        panel.frame,
        orientation: panel.dockOrientation,
        on: screen
      )
      : snapFrame(panel.frame, on: screen)

    if snapped.origin != panel.frame.origin {
      panel.setFrame(snapped, display: true, animate: true)
    }

    if let screen,
      let display = DockDisplayManager.descriptor(for: screen)
    {
      runtimeDisplayStates[panel.dockID] = RuntimeDisplayState(
        effectiveDisplayID: display.id,
        isUsingFallback: false
      )
      updateAutoHideGeometry(for: panel, on: display, restingFrame: snapped)
    } else {
      updateAutoHideGeometry(for: panel, restingFrame: snapped)
    }
    _ = persistPanelPlacement(panel, userInitiated: true)
    configManager.save()
    refreshPreferencesSnapshot()
  }

  /// `updateAutoHideGeometry(for:on:)` decides the auto-hide edge from the
  /// panel's live frame. Right after `setFrame(_:display:animate:)` that frame
  /// is still the one the panel is animating away from, so a dock dropped
  /// slightly off an edge would compute no edge, never schedule auto-hide, and
  /// persist its unsnapped position. Re-deciding the edge from `restingFrame`
  /// keeps the dock docked; every other caller passes no resting frame and is
  /// unaffected.
  func updateAutoHideGeometry(
    for panel: DockPanel,
    on preferredDisplay: DockDisplayDescriptor? = nil,
    restingFrame: NSRect
  ) {
    updateAutoHideGeometry(for: panel, on: preferredDisplay)
    panel.updateAutoHideEdge(restingFrame: restingFrame)
  }

  func dockPanelDidResignKey(_ panel: DockPanel) {
    endQuickLaunch(
      ifDockID: panel.dockID,
      reactivatePreviousApplication: false
    )
  }

  func dockPanelMenuDidBeginTracking(_ panel: DockPanel) {
    windowPreviewController.close(
      forDockID: panel.dockID,
      resetNativeController: false
    )
  }

  func currentIconSize(for panel: DockPanel) -> Double {
    dockStates[panel.dockID]?.iconSize ?? 48
  }

  func dockPanelDidResize(_ panel: DockPanel, proposedIconSize: Double) {
    let dockID = panel.dockID
    guard
      configManager.config.docks.contains(where: {
        $0.id == dockID
      }),
      let state = dockStates[dockID]
    else {
      return
    }

    if activeDockResizeIDs.insert(dockID).inserted {
      windowPreviewController.close(
        forDockID: dockID,
        resetNativeController: false
      )
      closeFolderStack(for: dockID)
      panel.revealImmediately()

      // A handle drag owns geometry until mouse-up. Letting a delayed
      // Preferences resize fire in the middle of it makes the panel jump
      // and can persist a transient origin.
      dockResizeWorkItems[dockID]?.cancel()
      dockResizeWorkItems.removeValue(forKey: dockID)
      dockResizeFinishWorkItems[dockID]?.cancel()
      dockResizeFinishWorkItems.removeValue(forKey: dockID)
    }

    let liveIconSize = DockConfig.clamp(
      proposedIconSize,
      to: DockConfig.iconSizeRange
    )
    guard state.iconSize != liveIconSize else { return }

    // Only publish the property which drives the live layout. The normal
    // preference pipeline republishes every DockState property, refreshes
    // Preferences, schedules persistence, and starts a competing 35 ms
    // resize for every pointer event.
    state.iconSize = liveIconSize
    scheduleLiveDockResize(panel)
  }

  func dockPanelDidFinishResize(_ panel: DockPanel) {
    let dockID = panel.dockID
    let wasLiveResize = activeDockResizeIDs.remove(dockID) != nil
    liveDockResizeWorkItems[dockID]?.cancel()
    liveDockResizeWorkItems.removeValue(forKey: dockID)

    guard wasLiveResize else {
      finishDockResize(panel)
      return
    }

    commitLiveDockResizeIconSize(for: dockID)

    // Give SwiftUI one display tick to commit the final icon size before
    // measuring the hosting view, then persist exactly once.
    let work = DispatchWorkItem { [weak self, weak panel] in
      guard let self, let panel,
        !self.activeDockResizeIDs.contains(dockID)
      else {
        return
      }
      self.dockResizeFinishWorkItems.removeValue(forKey: dockID)
      panel.resizeToFitContent()
      self.finishDockResize(panel)
    }
    dockResizeFinishWorkItems[dockID] = work
    DispatchQueue.main.asyncAfter(
      deadline: .now() + (1.0 / 60.0),
      execute: work
    )
  }

  func commitLiveDockResizeIconSize(for dockID: UUID) {
    guard
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == dockID
      }),
      let state = dockStates[dockID]
    else {
      return
    }

    var updated = configManager.config.docks[index]
    updated.apply(
      .iconSize(
        DockResizeGestureMath.committedIconSize(state.iconSize)
      ))
    configManager.config.docks[index] = updated
    state.iconSize = updated.iconSize
  }

  func scheduleLiveDockResize(_ panel: DockPanel) {
    let dockID = panel.dockID
    guard liveDockResizeWorkItems[dockID] == nil else { return }

    let work = DispatchWorkItem { [weak self, weak panel] in
      guard let self else { return }
      self.liveDockResizeWorkItems.removeValue(forKey: dockID)
      guard self.activeDockResizeIDs.contains(dockID),
        let panel
      else {
        return
      }
      panel.resizeToFitContent()
    }
    liveDockResizeWorkItems[dockID] = work
    DispatchQueue.main.asyncAfter(
      deadline: .now() + (1.0 / 60.0),
      execute: work
    )
  }

  func finishDockResize(_ panel: DockPanel) {
    let dockID = panel.dockID
    closeFolderStack(for: dockID)
    // A resize changes size, not placement. Snapping here used to add a
    // second sideways animation immediately after the user released the grip.
    panel.clampToVisibleFrame(on: effectiveScreen(for: panel))
    updateAutoHideGeometry(for: panel)
    _ = persistPanelPlacement(panel, userInitiated: false)
    configManager.save()
    refreshPreferencesSnapshot()
    scheduleMenuRefresh()

    if let pending = pendingAutoHideUpdates.removeValue(forKey: dockID) {
      updateAutoHideRuntime(
        for: dockID,
        enabled: pending.enabled,
        orientation: pending.orientation
      )
    } else if panel.autoHideWhenDocked {
      panel.scheduleAutoHide()
    }
  }
}
