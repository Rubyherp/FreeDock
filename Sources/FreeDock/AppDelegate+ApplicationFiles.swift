import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func activateDockItem(
    _ item: DockItem,
    sourceRect: CGRect,
    in panel: DockPanel
  ) {
    guard item.kind != .separator else { return }

    windowPreviewController.close(resetNativeController: false)
    if item.kind == .trash {
      closeFolderStack()
      guard let trashURL = TrashController.trashURL,
        NSWorkspace.shared.open(trashURL)
      else {
        NSSound.beep()
        return
      }
      return
    }
    if item.kind == .folder {
      if let controller = folderStackController,
        controller.dockID == panel.dockID,
        controller.itemID == item.id
      {
        closeFolderStack()
        return
      }

      closeFolderStack()
      let dockID = panel.dockID
      let itemID = item.id
      let controller = FolderStackPanelController(
        dockID: dockID,
        item: item,
        sourceRect: sourceRect,
        sourceDock: panel,
        recentFiles: configManager.config.recentFiles,
        onOpenURL: { [weak self] url in
          self?.openThroughFreeDock(url)
        },
        onClearRecentFiles: { [weak self] in
          self?.confirmAndClearRecentFiles()
        },
        onOptionsChanged: { [weak self] options in
          self?.updateFolderStackOptions(
            options,
            for: itemID,
            in: dockID
          )
        },
        onDidClose: { [weak self] in
          guard let self,
            self.folderStackController?.dockID == dockID,
            self.folderStackController?.itemID == itemID
          else {
            return
          }
          self.folderStackController = nil
          if self.hideRestoredDocksAfterFolderStack {
            self.hideDocksRestoredForQuickLaunch()
          }
        }
      )
      folderStackController = controller
      controller.show()
      return
    }

    closeFolderStack()
    guard FileManager.default.fileExists(atPath: item.path) else {
      NSSound.beep()
      return
    }
    openThroughFreeDock(
      URL(fileURLWithPath: item.path),
      knownKind: item.kind
    )
  }

  func openThroughFreeDock(
    _ url: URL,
    knownKind: DockItemKind? = nil
  ) {
    guard url.isFileURL,
      FileManager.default.fileExists(atPath: url.path)
    else {
      NSSound.beep()
      return
    }

    guard NSWorkspace.shared.open(url) else {
      NSSound.beep()
      return
    }

    let resolvedKind = knownKind ?? DockItem.pinnedItem(at: url)?.kind
    guard resolvedKind == .document else { return }
    recordRecentDocument(url)
  }

  func openThroughFreeDock(
    _ url: URL,
    withApplicationAt applicationURL: URL
  ) {
    _ = openFilesThroughFreeDock(
      [url],
      withApplicationAt: applicationURL
    )
  }

  @discardableResult
  func openFilesThroughFreeDock(
    _ urls: [URL],
    withApplicationAt applicationURL: URL,
    applicationName: String? = nil,
    presentsValidationErrors: Bool = true
  ) -> Bool {
    let preparation = prepareApplicationFileOpen(
      urls,
      withApplicationAt: applicationURL,
      applicationName: applicationName
    )
    guard case .ready(let request) = preparation else {
      if case .rejected(let title, let message) = preparation {
        if presentsValidationErrors {
          showApplicationFileOpenError(
            title: title,
            message: message
          )
        } else {
          NSSound.beep()
        }
      }
      return false
    }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = true
    configuration.allowsRunningApplicationSubstitution = false
    NSWorkspace.shared.open(
      request.fileURLs,
      withApplicationAt: request.applicationURL,
      configuration: configuration
    ) { [weak self] _, error in
      Task { @MainActor [weak self] in
        guard let self else { return }
        if let error {
          self.showApplicationFileOpenError(
            title: "Couldn’t Open with \(request.applicationName)",
            message: error.localizedDescription
          )
          return
        }
        self.recordRecentDocuments(request.fileURLs)
      }
    }
    return true
  }

  func canOpenFilesThroughFreeDock(
    _ urls: [URL],
    withApplicationAt applicationURL: URL,
    applicationName: String? = nil
  ) -> Bool {
    if case .ready = prepareApplicationFileOpen(
      urls,
      withApplicationAt: applicationURL,
      applicationName: applicationName
    ) {
      return true
    }
    return false
  }

  func prepareApplicationFileOpen(
    _ urls: [URL],
    withApplicationAt applicationURL: URL,
    applicationName: String?
  ) -> ApplicationFileOpenPreparation {
    let outcome = DockApplicationFileDropPlanner.plan(
      applicationURL: applicationURL,
      droppedURLs: urls
    )
    guard let plan = outcome.plan,
      FileManager.default.fileExists(
        atPath: plan.applicationURL.path
      ),
      DockItem.pinnedItem(at: plan.applicationURL)?.kind
        == .application
    else {
      return .rejected(
        title: "Application Isn’t Available",
        message: "FreeDock could not find the selected application."
      )
    }

    let fileURLs = canonicalUniqueURLs(plan.fileURLs)
    guard !fileURLs.isEmpty,
      fileURLs.allSatisfy({
        FileManager.default.fileExists(atPath: $0.path)
      })
    else {
      return .rejected(
        title: "Items Aren’t Available",
        message: "One or more selected items could not be found."
      )
    }

    let resolvedApplicationName =
      applicationName
      ?? applicationDisplayName(at: plan.applicationURL)
    guard
      fileURLs.allSatisfy({
        application(plan.applicationURL, canOpen: $0)
      })
    else {
      let itemCount = fileURLs.count
      return .rejected(
        title:
          "\(resolvedApplicationName) Can’t Open \(itemCount == 1 ? "This Item" : "These Items")",
        message:
          "The entire selection was cancelled. Move the \(itemCount == 1 ? "item" : "items") to an empty area of the dock if you want to pin \(itemCount == 1 ? "it" : "them") instead."
      )
    }

    return .ready(
      ApplicationFileOpenRequest(
        applicationURL: plan.applicationURL,
        fileURLs: fileURLs,
        applicationName: resolvedApplicationName
      )
    )
  }

  func application(
    _ applicationURL: URL,
    canOpen fileURL: URL
  ) -> Bool {
    let applicationIdentity = canonicalFileIdentity(
      applicationURL
    )
    return NSWorkspace.shared
      .urlsForApplications(toOpen: fileURL)
      .contains {
        canonicalFileIdentity($0) == applicationIdentity
      }
  }

  func canonicalUniqueURLs(_ urls: [URL]) -> [URL] {
    var seenIdentities = Set<String>()
    return urls.filter {
      seenIdentities.insert(
        canonicalFileIdentity($0)
      ).inserted
    }
  }

  func canonicalFileIdentity(_ url: URL) -> String {
    url.standardizedFileURL
      .resolvingSymlinksInPath()
      .path
  }

  func applicationDisplayName(at applicationURL: URL) -> String {
    let displayName = FileManager.default.displayName(
      atPath: applicationURL.path
    )
    return displayName.hasSuffix(".app")
      ? (displayName as NSString).deletingPathExtension
      : displayName
  }

  func showApplicationFileOpenError(
    title: String,
    message: String
  ) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .informational
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
  }

  func recordRecentDocument(_ url: URL) {
    recordRecentDocuments([url])
  }

  func recordRecentDocuments(_ urls: [URL]) {
    var records = configManager.config.recentFiles
    var didRecord = false
    let openedAt = Date()

    for (index, url) in urls.enumerated() {
      let plan = RecentFileHistoryPlanner.planRecording(
        url: url,
        displayName: FileManager.default.displayName(
          atPath: url.path
        ),
        openedAt: openedAt.addingTimeInterval(
          -Double(index) / 1_000
        ),
        records: records
      )
      guard plan.didRecord else { continue }
      records = plan.records
      didRecord = true
    }

    guard didRecord else { return }
    configManager.config.recentFiles = records
    configManager.saveHistory()
  }

  func chooseFilesToOpen(
    with item: DockItem,
    from sourceDock: DockPanel
  ) {
    guard item.kind == .application,
      let applicationURL = item.fileURL,
      FileManager.default.fileExists(
        atPath: applicationURL.path
      )
    else {
      NSSound.beep()
      return
    }

    let interactionToken = sourceDock.beginTransientInteraction()
    let openPanel = NSOpenPanel()
    let applicationName =
      item.label
      ?? applicationDisplayName(at: applicationURL)
    openPanel.title = "Open with \(applicationName)"
    openPanel.message = "Choose files or folders for \(applicationName) to open."
    openPanel.prompt = "Open"
    openPanel.canChooseFiles = true
    openPanel.canChooseDirectories = true
    openPanel.allowsMultipleSelection = true
    openPanel.resolvesAliases = true
    openPanel.treatsFilePackagesAsDirectories = false
    openPanel.begin { [weak self, weak sourceDock] response in
      sourceDock?.endTransientInteraction(interactionToken)
      guard response == .OK, let self else { return }
      _ = self.openFilesThroughFreeDock(
        openPanel.urls,
        withApplicationAt: applicationURL,
        applicationName: applicationName
      )
    }
  }

  func updateFolderStackOptions(
    _ options: FolderStackOptions,
    for itemID: UUID,
    in dockID: UUID
  ) {
    guard
      let dock = configManager.config.docks.first(where: {
        $0.id == dockID
      }),
      let itemIndex = dock.items.firstIndex(
        where: { $0.id == itemID && $0.kind == .folder }
      )
    else {
      return
    }

    guard dock.items[itemIndex].folderOptions != options else { return }
    var items = dock.items
    items[itemIndex].folderOptions = options
    replaceDockItems(
      items,
      for: dockID,
      preservingOpenFolderStack: true
    )
  }

  func closeFolderStack(for dockID: UUID? = nil) {
    guard let controller = folderStackController,
      dockID == nil || controller.dockID == dockID
    else {
      return
    }
    let shouldHideRestoredDocks =
      hideRestoredDocksAfterFolderStack
    hideRestoredDocksAfterFolderStack = false
    folderStackController = nil
    controller.close()
    if shouldHideRestoredDocks {
      hideDocksRestoredForQuickLaunch()
    }
  }

  func confirmAndClearRecentFiles() {
    guard !configManager.config.recentFiles.isEmpty else {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.messageText = "No Recent Files"
      alert.informativeText =
        "Open a document through FreeDock and it will appear in the Recent Files stack."
      alert.addButton(withTitle: "OK")
      alert.runModal()
      return
    }

    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Clear Recent Files history?"
    alert.informativeText =
      "This clears FreeDock’s local history only. Your documents will not be deleted or changed."
    alert.addButton(withTitle: "Cancel")
    let clearButton = alert.addButton(withTitle: "Clear History")
    clearButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    let recentFiles = configManager.config.recentFiles
    registerUndo("Clear Recent Files") { target in
      target.configManager.config.recentFiles = recentFiles
      target.configManager.save()
      target.refreshPreferencesSnapshot()
    }
    closeFolderStack()
    configManager.config.recentFiles.removeAll()
    configManager.save()
    rebuildMenu()
  }

}
