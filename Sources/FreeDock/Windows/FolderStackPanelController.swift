import Cocoa
import SwiftUI

/// The callbacks a folder stack panel fires for the dock that opened it.
struct FolderStackPanelActions {
  let onOpenURL: (URL) -> Void
  let onClearRecentFiles: () -> Void
  let onOptionsChanged: (FolderStackOptions) -> Void
  let onDidClose: () -> Void
}

@MainActor
final class FolderStackPanelController: NSObject, NSWindowDelegate {
  let dockID: UUID
  let itemID: UUID

  private let item: DockItem
  private let recentFiles: [RecentFileRecord]
  private var sourceRect: CGRect
  private weak var sourceDock: DockPanel?
  private let panel: FolderStackPanel
  private let actions: FolderStackPanelActions
  private var autoHideToken: UUID?
  // `nonisolated(unsafe)` only so `deinit` can uninstall the monitors this
  // object owns; every other access stays on the main actor.
  nonisolated(unsafe) private var localEventMonitor: Any?
  nonisolated(unsafe) private var globalEventMonitor: Any?
  private var isClosed = false
  private let interaction = FolderStackInteraction()

  init(
    dockID: UUID,
    item: DockItem,
    sourceRect: CGRect,
    sourceDock: DockPanel,
    recentFiles: [RecentFileRecord],
    actions: FolderStackPanelActions
  ) {
    self.dockID = dockID
    itemID = item.id
    self.item = item
    self.recentFiles = recentFiles
    self.sourceRect = sourceRect
    self.sourceDock = sourceDock
    self.actions = actions
    panel = FolderStackPanel(
      contentRect: CGRect(x: 0, y: 0, width: 492, height: 424)
    )
    super.init()
    panel.delegate = self
  }

  convenience init(
    dockID: UUID,
    item: DockItem,
    sourceRect: CGRect,
    sourceDock: DockPanel,
    recentFiles: [RecentFileRecord],
    onOpenURL: @escaping (URL) -> Void,
    onClearRecentFiles: @escaping () -> Void,
    onOptionsChanged: @escaping (FolderStackOptions) -> Void,
    onDidClose: @escaping () -> Void
  ) {
    self.init(
      dockID: dockID,
      item: item,
      sourceRect: sourceRect,
      sourceDock: sourceDock,
      recentFiles: recentFiles,
      actions: FolderStackPanelActions(
        onOpenURL: onOpenURL,
        onClearRecentFiles: onClearRecentFiles,
        onOptionsChanged: onOptionsChanged,
        onDidClose: onDidClose
      )
    )
  }

  func show() {
    guard !isClosed, let sourceDock else { return }

    TooltipManager.shared.hide()
    autoHideToken = sourceDock.beginTransientInteraction()

    let anchorRect = PanelAnchor.rect(
      sourceRect: sourceRect,
      sourceDock: sourceDock
    )
    sourceRect = anchorRect
    guard
      let screen = PanelAnchor.screen(
        containing: anchorRect,
        sourceDock: sourceDock
      )
    else {
      close()
      return
    }

    let placement = FolderStackPanelGeometry.placement(
      size: panel.frame.size,
      sourceRect: anchorRect,
      dockFrame: sourceDock.frameForPersistence,
      visibleFrame: screen.visibleFrame,
      orientation: sourceDock.dockOrientation
    )
    panel.setFrame(placement.frame, display: false)

    // The placement geometry can make the panel smaller on compact displays.
    // Pin the hosting view to an AppKit container instead of relying on its
    // 492×424 ideal size so SwiftUI always receives the actual panel size.
    let contentContainer = NSView(
      frame: CGRect(origin: .zero, size: placement.frame.size)
    )
    let hostingView = NSHostingView(rootView: stackView)
    hostingView.translatesAutoresizingMaskIntoConstraints = false
    contentContainer.addSubview(hostingView)
    NSLayoutConstraint.activate([
      hostingView.leadingAnchor.constraint(
        equalTo: contentContainer.leadingAnchor
      ),
      hostingView.trailingAnchor.constraint(
        equalTo: contentContainer.trailingAnchor
      ),
      hostingView.topAnchor.constraint(
        equalTo: contentContainer.topAnchor
      ),
      hostingView.bottomAnchor.constraint(
        equalTo: contentContainer.bottomAnchor
      ),
    ])
    panel.contentView = contentContainer
    sourceDock.addChildWindow(panel, ordered: .above)
    installEventMonitors()

    let reduceMotion = NSWorkspace.shared
      .accessibilityDisplayShouldReduceMotion
    panel.alphaValue = reduceMotion ? 1 : 0
    panel.makeKeyAndOrderFront(nil)
    if DockMotionPolicy.shouldAnimate(reduceMotion: reduceMotion) {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = DockMotionPolicy.duration(
          0.14,
          reduceMotion: reduceMotion
        )
        context.timingFunction = CAMediaTimingFunction(
          name: .easeOut
        )
        panel.animator().alphaValue = 1
      }
    }
  }

  func close() {
    guard !isClosed else { return }
    isClosed = true

    removeEventMonitors()
    if let sourceDock {
      sourceDock.removeChildWindow(panel)
    }
    panel.delegate = nil
    panel.orderOut(nil)
    panel.contentView = nil

    if let autoHideToken {
      sourceDock?.endTransientInteraction(autoHideToken)
      self.autoHideToken = nil
    }
    actions.onDidClose()
  }

  func windowWillClose(_: Notification) {
    close()
  }

  private var stackView: some View {
    FolderStackView(
      item: item,
      presentation: DockItemPresentation.resolve(item),
      recentFiles: recentFiles,
      interaction: interaction,
      onOpenURL: { [weak self] url in
        self?.requestOpen(url)
      },
      onOpenContainer: openContainerAction,
      onClearRecentFiles: clearRecentFilesAction,
      onOptionsChanged: { [weak self] options in
        self?.actions.onOptionsChanged(options)
      },
      onClose: { [weak self] in
        self?.close()
      }
    )
  }

  private var openContainerAction: (() -> Void)? {
    guard containerURL != nil else { return nil }
    return { [weak self] in
      self?.requestOpenContainer()
    }
  }

  private var clearRecentFilesAction: (() -> Void)? {
    guard item.smartStackSource == .recentFiles else { return nil }
    return { [weak self] in
      self?.requestClearRecentFiles()
    }
  }

  private var containerURL: URL? {
    let candidate: URL?
    switch item.smartStackSource {
    case .recentFiles:
      candidate = nil
    case .downloads:
      candidate =
        FileManager.default.urls(
          for: .downloadsDirectory,
          in: .userDomainMask
        ).first?.standardizedFileURL
    case nil:
      candidate = item.fileURL
    }

    guard let candidate,
      FileManager.default.fileExists(atPath: candidate.path)
    else {
      return nil
    }
    return candidate
  }

  private func requestOpenContainer() {
    guard let containerURL else { return }
    requestOpen(containerURL)
  }

  private func requestOpen(_ url: URL) {
    let action = actions.onOpenURL
    close()
    action(url)
  }

  private func requestClearRecentFiles() {
    let action = actions.onClearRecentFiles
    close()
    action()
  }

  private func installEventMonitors() {
    localEventMonitor = NSEvent.addLocalMonitorForEvents(
      matching: [.keyDown, .leftMouseDown, .rightMouseDown]
    ) { [weak self] event in
      guard let self else { return event }

      if event.type == .keyDown, event.keyCode == 53 {
        self.close()
        return nil
      }
      if event.type == .keyDown, event.window === self.panel,
        self.interaction.handleKey?(event.keyCode, event.modifierFlags) == true
      {
        return nil
      }
      guard
        event.type == .leftMouseDown
          || event.type == .rightMouseDown,
        event.window !== self.panel
      else {
        return event
      }

      let point =
        event.window.map {
          $0.convertPoint(toScreen: event.locationInWindow)
        } ?? NSEvent.mouseLocation
      if self.sourceRect.contains(point) {
        return event
      }
      self.close()
      return event
    }

    globalEventMonitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown]
    ) { [weak self] _ in
      Task { @MainActor in
        self?.close()
      }
    }
  }

  private func removeEventMonitors() {
    if let localEventMonitor {
      NSEvent.removeMonitor(localEventMonitor)
      self.localEventMonitor = nil
    }
    if let globalEventMonitor {
      NSEvent.removeMonitor(globalEventMonitor)
      self.globalEventMonitor = nil
    }
  }

  deinit {
    if let localEventMonitor { NSEvent.removeMonitor(localEventMonitor) }
    if let globalEventMonitor { NSEvent.removeMonitor(globalEventMonitor) }
  }
}

final class FolderStackPanel: NSPanel {
  init(contentRect: CGRect) {
    super.init(
      contentRect: contentRect,
      styleMask: [.borderless, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    isFloatingPanel = true
    becomesKeyOnlyIfNeeded = false
    hidesOnDeactivate = false
    level = .popUpMenu
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    isMovable = false
    isReleasedWhenClosed = false
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}
