import SwiftUI
import UniformTypeIdentifiers

extension DockContentView {
  /// The trailing "+" area and an empty dock are where users aim to add an app,
  /// so they must accept Finder drops as well as internal item moves.
  func appendDropDelegate(isTargeted: Binding<Bool>) -> DockShelfDropDelegate {
    DockShelfDropDelegate(
      isEnabled: !state.isQuickLaunchPresented,
      isTargeted: isTargeted,
      itemDelegate: itemDropDelegate(destination: .trailing, isTargeted: isTargeted),
      onFileDrop: handleFileDrop
    )
  }

  func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
    if externalFileDropClaimState.shouldSuppressParentPinDrop {
      return true
    }
    guard !externalFileDropClaimState.isOperationInProgress else {
      NSSound.beep()
      return false
    }

    let relevant = providers.filter {
      $0.hasItemConformingToTypeIdentifier(
        UTType.fileURL.identifier
      )
    }
    guard !relevant.isEmpty else { return false }

    let operationID = beginExternalFileDropOperation()
    loadDroppedURLs(relevant, operationID: operationID) { urls in
      addDroppedItems(urls)
    }
    return true
  }

  func handleApplicationFileDrop(
    _ providers: [NSItemProvider],
    onto item: DockItem,
    operationID: UUID
  ) -> Bool {
    folderDropCopies = NSEvent.modifierFlags.contains(.option)
    springLoadWork?.cancel()
    let relevant = providers.filter {
      $0.hasItemConformingToTypeIdentifier(
        UTType.fileURL.identifier
      )
    }
    guard !relevant.isEmpty else {
      NSSound.beep()
      finishExternalFileDropOperation(operationID)
      return true
    }

    guard applicationFileDropPresentation != .rejected else {
      NSSound.beep()
      finishExternalFileDropOperation(operationID)
      return true
    }

    if let applicationFileDropURLs {
      performApplicationFileDrop(
        applicationFileDropURLs,
        onto: item
      )
      finishExternalFileDropOperation(operationID)
      return true
    }

    loadDroppedURLs(relevant, operationID: operationID) { urls in
      performApplicationFileDrop(
        urls,
        onto: item
      )
    }
    return true
  }

  /// Loads the providers for a claimed drop operation and runs `onSuccess`
  /// with the resolved URLs when every provider loaded. A stale operation is
  /// ignored; a partially failed load beeps, and either way the claimed
  /// operation is finished afterwards.
  func loadDroppedURLs(
    _ providers: [NSItemProvider],
    operationID: UUID,
    onSuccess: @escaping @MainActor ([URL]) -> Void
  ) {
    loadFileDropProviders(providers) { result in
      guard
        externalFileDropClaimState.activeOperationID
          == operationID
      else {
        return
      }
      if result.failedInputIndices.isEmpty {
        onSuccess(result.urls)
      } else {
        NSSound.beep()
      }
      finishExternalFileDropOperation(operationID)
    }
  }

  func performApplicationFileDrop(
    _ urls: [URL],
    onto item: DockItem
  ) {
    if let destination = FolderFileTransfer.destination(for: item) {
      let copy = folderDropCopies
      Task { @MainActor in
        let errors = await Task.detached(priority: .userInitiated) {
          FolderFileTransfer.transfer(urls, destination: destination, copy: copy)
        }.value
        if !errors.isEmpty {
          let alert = NSAlert()
          alert.messageText = "Some files could not be transferred"
          alert.informativeText = errors.joined(separator: "\n")
          alert.runModal()
        }
      }
      return
    }
    if item.kind == .trash {
      guard actions.onMoveFilesToTrash(urls) else {
        NSSound.beep()
        return
      }
      return
    }
    if urls.contains(where: shouldPinAsDockItem) {
      addDroppedItems(urls)
      return
    }

    guard actions.onCanOpenFilesWithApplication(item, urls) else {
      NSSound.beep()
      return
    }
    _ = actions.onOpenFilesWithApplication(item, urls)
  }

  func shouldPinAsDockItem(_ url: URL) -> Bool {
    url.pathExtension.caseInsensitiveCompare("app")
      == .orderedSame
      || DockItem.pinnedItem(at: url)?.kind == .application
  }

  func loadFileDropProviders(
    _ providers: [NSItemProvider],
    completion:
      @escaping @MainActor (
        OrderedFileDropLoadResult
      ) -> Void
  ) {
    let accumulator = OrderedFileDropAccumulator(
      count: providers.count
    )
    for (index, provider) in providers.enumerated() {
      provider.loadDataRepresentation(
        forTypeIdentifier: UTType.fileURL.identifier
      ) { data, _ in
        let url = data.flatMap {
          URL(dataRepresentation: $0, relativeTo: nil)
        }
        guard
          let result = accumulator.store(
            url,
            at: index
          )
        else {
          return
        }
        DispatchQueue.main.async {
          completion(result)
        }
      }
    }
  }

  func addDroppedItems(_ urls: [URL]) {
    let plan = DockItemPlanner.planAdding(
      urls: urls,
      to: displayedItems ?? items
    )
    guard plan.addedCount > 0 else { return }
    commitItems(plan.items)
  }

  func canTargetApplicationFileDrop(
    _ item: DockItem
  ) -> Bool {
    !state.isQuickLaunchPresented
      && ((item.kind == .application && item.fileURL != nil)
        || item.kind == .trash || FolderFileTransfer.destination(for: item) != nil)
  }

  func beginApplicationFileDropPreflight(
    _ providers: [NSItemProvider],
    onto item: DockItem
  ) {
    actions.onDismissWindowPreview()
    guard !externalFileDropClaimState.isOperationInProgress
    else {
      return
    }

    let preflightID = UUID()
    applicationFileDropTargetItem = item.id
    applicationFileDropPresentation = .checking
    applicationFileDropURLs = nil
    applicationFileDropPreflightID = preflightID
    springLoadWork?.cancel()
    if FolderFileTransfer.destination(for: item) != nil {
      let work = DispatchWorkItem {
        guard applicationFileDropTargetItem == item.id else { return }
        actions.onItemActivation(item, NSRect(origin: NSEvent.mouseLocation, size: .zero))
      }
      springLoadWork = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }
    externalFileDropClaimState.applicationTargetEntered(
      itemID: item.id
    )
    TooltipManager.shared.hide()
    beginExternalFileDropInteraction()

    let relevant = providers.filter {
      $0.hasItemConformingToTypeIdentifier(
        UTType.fileURL.identifier
      )
    }
    guard !relevant.isEmpty else {
      setApplicationFileDropPresentation(
        .rejected,
        for: item,
        itemCount: providers.count
      )
      return
    }

    loadFileDropProviders(relevant) { result in
      guard applicationFileDropPreflightID == preflightID,
        applicationFileDropTargetItem == item.id,
        !externalFileDropClaimState.isOperationInProgress
      else {
        return
      }

      guard result.failedInputIndices.isEmpty,
        !result.urls.isEmpty
      else {
        applicationFileDropURLs = nil
        setApplicationFileDropPresentation(
          .rejected,
          for: item,
          itemCount: relevant.count
        )
        return
      }

      applicationFileDropURLs = result.urls
      if let destination = FolderFileTransfer.destination(for: item) {
        setApplicationFileDropPresentation(
          FolderFileTransfer.validate(result.urls, destination: destination) ? .open : .rejected,
          for: item, itemCount: result.urls.count)
      } else if item.kind == .trash {
        setApplicationFileDropPresentation(
          actions.onCanMoveFilesToTrash(result.urls)
            ? .trash
            : .rejected,
          for: item,
          itemCount: result.urls.count
        )
      } else if result.urls.contains(where: shouldPinAsDockItem) {
        let plan = DockItemPlanner.planAdding(
          urls: result.urls,
          to: displayedItems ?? items
        )
        setApplicationFileDropPresentation(
          plan.addedCount > 0 ? .pin : .rejected,
          for: item,
          itemCount: result.urls.count
        )
      } else {
        setApplicationFileDropPresentation(
          actions.onCanOpenFilesWithApplication(item, result.urls)
            ? .open
            : .rejected,
          for: item,
          itemCount: result.urls.count
        )
      }
    }
  }

  func setApplicationFileDropPresentation(
    _ presentation: ApplicationFileDropPresentation,
    for item: DockItem,
    itemCount: Int
  ) {
    applicationFileDropPresentation = presentation
    guard presentation != .checking else { return }

    let applicationName =
      item.label
      ?? item.fileURL.map {
        FileManager.default.displayName(atPath: $0.path)
      }
      ?? "this application"
    let count = max(1, itemCount)
    let noun = count == 1 ? "item" : "items"
    let announcement: String
    switch presentation {
    case .checking:
      return
    case .open:
      announcement =
        item.kind == .folder
        ? "Move \(count) \(noun) into \(applicationName). Hold Option to copy."
        : "\(applicationName) can open \(count) \(noun)."
    case .pin:
      announcement =
        "Add \(count) \(noun) to \(state.name)."
    case .rejected:
      announcement =
        "Drop unavailable for \(applicationName)."
    case .trash:
      announcement = "Move \(count) \(noun) to Trash."
    }

    NSAccessibility.post(
      element: panel,
      notification: .announcementRequested,
      userInfo: [
        .announcement: announcement,
        .priority:
          NSAccessibilityPriorityLevel.medium.rawValue,
      ]
    )
  }

  func endApplicationFileDropPreflight(
    itemID: DockItem.ID
  ) {
    externalFileDropClaimState.applicationTargetExited(
      itemID: itemID
    )
    guard applicationFileDropTargetItem == itemID,
      !externalFileDropClaimState.isOperationInProgress
    else {
      return
    }

    clearApplicationFileDropPresentation()
    endExternalFileDropInteractionIfPossible()
  }

  func clearApplicationFileDropPresentation() {
    springLoadWork?.cancel()
    springLoadWork = nil
    applicationFileDropTargetItem = nil
    applicationFileDropPresentation = nil
    applicationFileDropURLs = nil
    applicationFileDropPreflightID = nil
  }

  func claimApplicationFileDrop(
    itemID: DockItem.ID
  ) -> UUID {
    applicationFileDropTargetItem = itemID
    applicationFileDropPreflightID = nil
    return beginExternalFileDropOperation(
      claimingApplicationItemID: itemID
    )
  }

  func updateExternalFileDropTargeting(_ targeted: Bool) {
    if targeted {
      actions.onDismissWindowPreview()
      beginExternalFileDropInteraction()
    } else {
      endExternalFileDropInteractionIfPossible()
    }
  }

  func beginExternalFileDropOperation(
    claimingApplicationItemID: DockItem.ID? = nil
  ) -> UUID {
    let operationID = UUID()
    if let claimingApplicationItemID {
      externalFileDropClaimState.claimApplicationDrop(
        itemID: claimingApplicationItemID,
        operationID: operationID
      )
      externalFileDropClaimState.applicationTargetExited(
        itemID: claimingApplicationItemID
      )
      DispatchQueue.main.async {
        _ =
          externalFileDropClaimState
          .releaseDispatchSuppression(for: operationID)
        endExternalFileDropInteractionIfPossible()
      }
    } else {
      externalFileDropClaimState.beginOperation(
        operationID: operationID
      )
    }
    beginExternalFileDropInteraction()
    externalFileDropExpiryWorkItem?.cancel()
    let work = DispatchWorkItem {
      guard
        externalFileDropClaimState.activeOperationID
          == operationID
      else {
        return
      }
      NSSound.beep()
      finishExternalFileDropOperation(operationID)
    }
    externalFileDropExpiryWorkItem = work
    DispatchQueue.main.asyncAfter(
      deadline: .now() + 30,
      execute: work
    )
    return operationID
  }

  func finishExternalFileDropOperation(
    _ operationID: UUID
  ) {
    guard
      externalFileDropClaimState.finishOperation(
        operationID
      )
    else {
      return
    }
    externalFileDropExpiryWorkItem?.cancel()
    externalFileDropExpiryWorkItem = nil
    clearApplicationFileDropPresentation()
    endExternalFileDropInteractionIfPossible()
  }

  func beginExternalFileDropInteraction() {
    guard externalFileDropInteractionToken == nil else { return }
    externalFileDropInteractionToken =
      panel.beginTransientInteraction()
  }

  func endExternalFileDropInteractionIfPossible() {
    guard !isTargeted,
      applicationFileDropTargetItem == nil,
      !externalFileDropClaimState.isOperationInProgress,
      !externalFileDropClaimState
        .shouldSuppressParentPinDrop,
      let token = externalFileDropInteractionToken
    else {
      return
    }
    externalFileDropInteractionToken = nil
    panel.endTransientInteraction(token)
  }

  /// AppKit reports the end of every drag session, including the ones SwiftUI
  /// never tells us about: an Escape-cancelled drag, or a target rebuilt
  /// mid-drag leaves `dropExited` undelivered. Without this the shelf stays
  /// suspended — no magnification, tooltips, window previews or dynamic-app
  /// refresh — until another drag happens to enter and exit.
  func finishExternalFileDragSession() {
    isTargeted = false
    trailingTargeted = false
    isDropTargeted = false
    // The per-item binding setter is the only other writer, and SwiftUI withholds
    // `dropExited` when it rebuilds the target mid-drag: without this a cancelled
    // drag leaves the last icon painted as the drop target.
    dropTargetItem = nil
    // A claimed drop owns its own teardown: its completion or its expiry
    // cancels the claim and clears the presentation. Resetting the claim here
    // would make that pending completion look stale and lose the payload.
    guard !externalFileDropClaimState.isOperationInProgress
    else {
      return
    }
    tearDownExternalFileDropInteraction()
  }

  func tearDownExternalFileDropInteraction() {
    dropTargetItem = nil
    externalFileDropExpiryWorkItem?.cancel()
    externalFileDropExpiryWorkItem = nil
    externalFileDropClaimState.reset()
    clearApplicationFileDropPresentation()
    guard let token = externalFileDropInteractionToken else {
      return
    }
    externalFileDropInteractionToken = nil
    panel.endTransientInteraction(token)
  }

  func dragProvider(for item: DockItem) -> NSItemProvider {
    guard !state.isQuickLaunchPresented else {
      return NSItemProvider()
    }
    actions.onDismissWindowPreview()
    TooltipManager.shared.hide()
    return itemDragCoordinator.beginDrag(
      profileID: profileID,
      sourceDockID: panel.dockID,
      itemID: item.id
    )
  }

  func itemDropDelegate(
    destination: DockItemTransferDestination,
    isTargeted: Binding<Bool>
  ) -> DockItemDropDelegate {
    DockItemDropDelegate(
      profileID: profileID,
      targetDockID: panel.dockID,
      destination: destination,
      coordinator: itemDragCoordinator,
      isEnabled: !state.isQuickLaunchPresented,
      isTargeted: isTargeted,
      onTransfer: actions.onItemTransfer
    )
  }

  func dropTargetBinding(
    for itemID: DockItem.ID
  ) -> Binding<Bool> {
    Binding(
      get: { dropTargetItem == itemID },
      set: { targeted in
        if targeted {
          dropTargetItem = itemID
        } else if dropTargetItem == itemID {
          dropTargetItem = nil
        }
      }
    )
  }

}
