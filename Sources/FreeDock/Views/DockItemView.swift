import Cocoa
import SwiftUI

enum DockApplicationHoverTooltip {
  static func text(
    displayName: String,
    isWindowSwitchingEnabled: Bool,
    isThumbnailCaptureEnabled _: Bool
  ) -> String {
    guard isWindowSwitchingEnabled else {
      return "Right-click to enable window switching"
    }
    // Thumbnail permission affects only card artwork. Once switching is
    // enabled, use the normal Dock-style app label and let the preview
    // panel explain its own thumbnail state.
    return displayName
  }
}

extension View {
  @ViewBuilder
  fileprivate func optionalAccessibilityAction(
    named name: String,
    isEnabled: Bool,
    action: @escaping () -> Void
  ) -> some View {
    if isEnabled {
      accessibilityAction(named: Text(name), action)
    } else {
      self
    }
  }
}

struct DockItemView: View {
  let item: DockItem
  let iconSize: Double
  let scale: CGFloat
  var tooltipMagnification: CGFloat = 1
  var onScreenRectChanged: (NSRect) -> Void = { _ in }
  let onActivate: (NSRect) -> Void
  let onRemove: () -> Void
  let isTransientApplication: Bool
  let onKeepInDock: () -> Void
  let onFolderOptionsChanged: (FolderStackOptions) -> Void
  let hasRecentFiles: () -> Bool
  let onClearRecentFilesRequested: () -> Void
  let onOpenDocumentWithApplication: (URL) -> Void
  let onChooseFilesForApplication: () -> Void
  let onEmptyTrashRequested: () -> Void
  let onRenameRequested: () -> Void
  let onChooseCustomIconRequested: () -> Void
  let onRestoreOriginalIconRequested: () -> Void
  let onApplicationHoverChanged: (Bool, NSRect) -> Void
  let onShowApplicationWindows: (NSRect) -> Void
  let onEnableWindowThumbnails: () -> Void
  let isWindowPreviewAccessibilityTrusted: () -> Bool
  let isWindowPreviewScreenCaptureTrusted: () -> Bool

  let isRunning: Bool
  let isInteractionSuspended: Bool
  @ObservedObject private var trashMonitor = TrashMonitor.shared
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityDifferentiateWithoutColor)
  private var differentiateWithoutColor
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @State private var presentation: DockItemPresentation?
  @State private var isHovering = false
  @Binding var hoveredItem: UUID?
  @State private var screenRect: NSRect = .zero
  @State private var bouncing = false

  let orientation: Orientation
  let showRunningIndicator: Bool
  let indicatorColor: Color
  let isQuickLaunchSelected: Bool
  let quickLaunchResultPosition: Int?
  let quickLaunchResultCount: Int

  private var resolvedPresentation: DockItemPresentation {
    presentation ?? DockItemPresentation.resolve(item)
  }

  private var magnificationAnchor: UnitPoint {
    orientation == .horizontal ? .bottom : .center
  }

  private var hoverOffset: CGSize {
    orientation == .horizontal && !isInteractionSuspended
      ? CGSize(width: 0, height: isHovering ? -1 : 0)
      : .zero
  }

  var body: some View {
    Button(action: activate) {
      ZStack {
        Image(nsImage: resolvedPresentation.icon)
          .resizable()
          .frame(width: iconSize, height: iconSize)
          .saturation(resolvedPresentation.isAvailable ? 1 : 0.15)
          .opacity(resolvedPresentation.isAvailable ? 1 : 0.58)
          .shadow(
            color: .black.opacity(isHovering ? 0.16 : 0.08),
            radius: isHovering ? 5 : 2,
            x: 0,
            y: 3
          )
          .overlay(alignment: .bottomTrailing) {
            itemBadge
          }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .focusable(false)
    .padding(4)
    .scaleEffect(scale, anchor: magnificationAnchor)
    .offset(y: bouncing && orientation == .horizontal ? -5 : 0)
    .offset(x: bouncing && orientation == .vertical ? 5 : 0)
    .animation(
      reduceMotion
        ? nil
        : .interpolatingSpring(stiffness: 300, damping: 12),
      value: bouncing
    )
    // Pointer-driven magnification updates every mouse move; a spring restarted
    // on each sample reads as wobble, so track with a short ease-out instead.
    .animation(
      reduceMotion
        ? nil
        : .easeOut(duration: 0.1),
      value: scale
    )
    .offset(hoverOffset)
    // Magnification is a visual scale, never a layout change: growing the cell
    // would move every sibling, which both stutters and shifts the dock's end.
    .frame(
      width: iconSize + 9,
      height: iconSize + 11
    )
    .overlay(alignment: orientation == .horizontal ? .bottom : .leading) {
      runningIndicator
        .padding(orientation == .horizontal ? .bottom : .leading, 2)
        .allowsHitTesting(false)
    }
    .contentShape(Rectangle())
    .background(
      ScreenRectReader { updatedScreenRect in
        guard screenRect != updatedScreenRect else { return }
        screenRect = updatedScreenRect
        onScreenRectChanged(updatedScreenRect)
        if isHovering,
          item.kind == .application,
          isRunning
        {
          onApplicationHoverChanged(true, updatedScreenRect)
        }
      }
    )
    .onHover(perform: updateHover)
    .onChange(of: isInteractionSuspended) { suspended in
      if suspended { updateHover(false) }
    }
    .onDisappear { updateHover(false) }
    .animation(
      reduceMotion ? nil : .easeOut(duration: 0.15),
      value: isHovering
    )
    .contextMenu { itemContextMenu }
    .accessibilityLabel(resolvedPresentation.displayName)
    .accessibilityValue(accessibilityValue)
    .accessibilityHint(accessibilityHint)
    .accessibilityAddTraits(
      isQuickLaunchSelected ? .isSelected : []
    )
    .optionalAccessibilityAction(
      named: "Show in Finder",
      isEnabled: item.fileURL != nil,
      action: showInFinder
    )
    .optionalAccessibilityAction(
      named: "Rename",
      isEnabled: !isTransientApplication
        && item.kind != .trash
        && item.kind != .separator,
      action: onRenameRequested
    )
    .optionalAccessibilityAction(
      named: "Remove from Dock",
      isEnabled: !isTransientApplication && item.kind != .trash,
      action: onRemove
    )
    .optionalAccessibilityAction(
      named: "Keep in Dock",
      isEnabled: isTransientApplication,
      action: onKeepInDock
    )
    .onAppear(perform: refreshPresentation)
    .onChange(of: item) { _ in refreshPresentation() }
    .onChange(of: trashMonitor.isEmpty) { _ in
      if item.kind == .trash { refreshPresentation() }
    }
  }

  @ViewBuilder
  private var runningIndicator: some View {
    Circle()
      .fill(indicatorColor.opacity(0.78))
      .overlay(
        Circle().stroke(
          Color.primary,
          lineWidth: differentiateWithoutColor
            || colorSchemeContrast == .increased
            ? 1.25
            : 0
        )
      )
      .frame(width: 4, height: 4)
      .shadow(color: .black.opacity(0.16), radius: 1, y: 1)
      .opacity(isRunning && showRunningIndicator ? 1 : 0)
      .scaleEffect(isRunning && showRunningIndicator ? 1 : 0.35)
      .animation(
        reduceMotion
          ? nil
          : .spring(response: 0.35, dampingFraction: 0.65),
        value: isRunning && showRunningIndicator
      )
      .accessibilityHidden(true)
  }

  @ViewBuilder
  private var itemBadge: some View {
    if !resolvedPresentation.isAvailable {
      Image(systemName: "questionmark")
        .font(.system(size: max(9, iconSize * 0.2), weight: .bold))
        .foregroundStyle(.white)
        .padding(max(3, iconSize * 0.055))
        .background(.secondary.opacity(0.78), in: Circle())
        .offset(x: 2, y: 2)
        .accessibilityHidden(true)
    } else if let badgeSymbolName = resolvedPresentation.badgeSymbolName {
      Image(systemName: badgeSymbolName)
        .font(.system(size: max(8, iconSize * 0.18), weight: .bold))
        .foregroundStyle(.white)
        .padding(max(3, iconSize * 0.06))
        .background(.black.opacity(0.62), in: Circle())
        .overlay(Circle().stroke(.white.opacity(0.32), lineWidth: 0.5))
        .offset(x: 2, y: 2)
        .accessibilityHidden(true)
    }
  }

  @ViewBuilder
  private var itemContextMenu: some View {
    if item.kind == .trash {
      trashMenu
    } else if item.smartStackSource == .recentFiles {
      recentFilesMenu
    } else if item.smartStackSource == .downloads {
      downloadsMenu
    } else if item.kind == .folder {
      folderMenu
    } else if item.kind == .application {
      applicationMenu
    } else {
      documentMenu
    }

    if item.fileURL != nil, item.kind != .folder {
      Divider()
      Button("Show in Finder") { showInFinder() }
        .disabled(!resolvedPresentation.isAvailable)
      Button("Copy Path") { copyPath() }
    }
    if !isTransientApplication, item.kind != .trash {
      Divider()
      Button("Rename…", action: onRenameRequested)
      Button("Choose Custom Icon…", action: onChooseCustomIconRequested)
      if item.customIconData != nil {
        Button(
          "Restore Original Icon",
          action: onRestoreOriginalIconRequested
        )
      }
    }
    Divider()
    if isTransientApplication {
      Button("Keep in Dock", action: onKeepInDock)
    } else {
      Button("Remove from Dock", role: .destructive) { onRemove() }
    }
  }

  @ViewBuilder
  private var trashMenu: some View {
    Button("Open Trash") { activate() }
    Divider()
    Button(
      "Empty Trash…",
      role: .destructive,
      action: onEmptyTrashRequested
    )
    .disabled(trashMonitor.isEmpty)
  }

  @ViewBuilder
  private var applicationMenu: some View {
    if let bundleID = resolvedPresentation.bundleID {
      let state = DockApplicationActionController()
        .state(forBundleIdentifier: bundleID)
      if state.isRunning {
        if state.isHidden {
          Button("Show \(resolvedPresentation.displayName)") {
            performApplicationAction(.show, bundleID: bundleID)
          }
        } else {
          Button("Bring \(resolvedPresentation.displayName) to Front") {
            performApplicationAction(.activate, bundleID: bundleID)
          }
        }

        if state.visibleInstanceCount > 0 {
          Button(
            state.instanceCount > 1
              ? "Hide All Instances"
              : "Hide \(resolvedPresentation.displayName)"
          ) {
            performApplicationAction(.hide, bundleID: bundleID)
          }
        }

        Button(
          state.instanceCount > 1
            ? "Quit All Instances"
            : "Quit \(resolvedPresentation.displayName)"
        ) {
          performApplicationAction(.quit, bundleID: bundleID)
        }
      } else {
        Button("Open") { activate() }
          .disabled(!resolvedPresentation.isAvailable)
      }
    } else {
      Button("Open") { activate() }
        .disabled(!resolvedPresentation.isAvailable)
    }

    let hasWindowPreviewAccess =
      isWindowPreviewAccessibilityTrusted()
    if hasWindowPreviewAccess {
      Button("Show Windows…") {
        onShowApplicationWindows(screenRect)
      }
      .disabled(
        !resolvedPresentation.isAvailable
          || !isRunning
      )

      if !isWindowPreviewScreenCaptureTrusted() {
        Button("Enable Window Thumbnails…") {
          onEnableWindowThumbnails()
        }
        .disabled(!resolvedPresentation.isAvailable)
      }
    } else {
      Button("Enable Window Switching…") {
        onShowApplicationWindows(screenRect)
      }
      .disabled(!resolvedPresentation.isAvailable)
    }

    Divider()
    Button(
      "Open Files with \(resolvedPresentation.displayName)…",
      action: onChooseFilesForApplication
    )
    .disabled(!resolvedPresentation.isAvailable)
  }

  @ViewBuilder
  private var documentMenu: some View {
    Button("Open") { activate() }
      .disabled(!resolvedPresentation.isAvailable)

    Menu("Open With") {
      OpenWithMenuContents(load: { openWithApplications }, open: onOpenDocumentWithApplication)
    }
  }

  @ViewBuilder
  private var folderMenu: some View {
    Button("Show Contents") { activate() }
      .disabled(!resolvedPresentation.isAvailable)
    Button("Open in Finder") {
      NSWorkspace.shared.open(URL(fileURLWithPath: item.path))
    }
    .disabled(!resolvedPresentation.isAvailable)

    stackOptionsMenu

    Divider()
    Button("Copy Path") { copyPath() }
  }

  @ViewBuilder
  private var downloadsMenu: some View {
    Button("Show Downloads") { activate() }
      .disabled(downloadsURL == nil)
    Button("Open Downloads in Finder") {
      guard let downloadsURL else { return }
      NSWorkspace.shared.open(downloadsURL)
    }
    .disabled(downloadsURL == nil)

    stackOptionsMenu
  }

  @ViewBuilder
  private var recentFilesMenu: some View {
    Button("Show Recent Files") { activate() }
    stackOptionsMenu
    Divider()
    Button(
      "Clear Recent Files…",
      role: .destructive,
      action: onClearRecentFilesRequested
    )
    .disabled(!hasRecentFiles())
  }

  @ViewBuilder
  private var stackOptionsMenu: some View {
    Menu("View As") {
      presentationToggle("Automatic", value: .automatic)
      presentationToggle("Grid", value: .grid)
      presentationToggle("List", value: .list)
    }

    Menu("Sort By") {
      if item.smartStackSource == .recentFiles {
        sortOrderToggle("Recently Opened", value: .recentlyOpened)
      }
      sortOrderToggle("Name", value: .name)
      sortOrderToggle("Date Modified", value: .dateModified)
      sortOrderToggle("Kind", value: .kind)
    }

    if item.smartStackSource != .recentFiles {
      Toggle("Show Hidden Files", isOn: showHiddenFilesBinding)
    }
  }

  private func presentationToggle(
    _ title: String,
    value: FolderStackOptions.Presentation
  ) -> some View {
    Toggle(
      title,
      isOn: Binding(
        get: { resolvedFolderOptions.presentation == value },
        set: { selected in
          guard selected else { return }
          updateFolderPresentation(value)
        }
      )
    )
  }

  private func sortOrderToggle(
    _ title: String,
    value: FolderStackOptions.SortOrder
  ) -> some View {
    Toggle(
      title,
      isOn: Binding(
        get: { resolvedFolderOptions.sortOrder == value },
        set: { selected in
          guard selected else { return }
          updateFolderSortOrder(value)
        }
      )
    )
  }

  private var downloadsURL: URL? {
    guard item.smartStackSource == .downloads,
      let url = FileManager.default.urls(
        for: .downloadsDirectory,
        in: .userDomainMask
      ).first?.standardizedFileURL,
      FileManager.default.fileExists(atPath: url.path)
    else {
      return nil
    }
    return url
  }

  private var resolvedFolderOptions: FolderStackOptions {
    var options =
      item.folderOptions
      ?? item.smartStackSource?.defaultOptions
      ?? FolderStackOptions()
    if item.smartStackSource == .recentFiles {
      options.showHiddenFiles = false
    } else if options.sortOrder == .recentlyOpened {
      options.sortOrder =
        item.smartStackSource?.defaultOptions.sortOrder
        ?? .name
    }
    return options
  }

  private var showHiddenFilesBinding: Binding<Bool> {
    Binding(
      get: { resolvedFolderOptions.showHiddenFiles },
      set: { showHiddenFiles in
        var options = resolvedFolderOptions
        options.showHiddenFiles = showHiddenFiles
        onFolderOptionsChanged(options)
      }
    )
  }

  private var openWithApplications: [OpenWithApplication] {
    guard item.kind == .document,
      resolvedPresentation.isAvailable,
      let documentURL = item.fileURL
    else {
      return []
    }

    let defaultApplicationKey = NSWorkspace.shared
      .urlForApplication(toOpen: documentURL)?
      .standardizedFileURL
      .resolvingSymlinksInPath()
      .path
    var seenPaths = Set<String>()
    var applications = NSWorkspace.shared
      .urlsForApplications(toOpen: documentURL)
      .compactMap { url -> OpenWithApplication? in
        let standardizedURL = url.standardizedFileURL
        let key =
          standardizedURL
          .resolvingSymlinksInPath()
          .path
        guard seenPaths.insert(key).inserted else { return nil }
        let displayName = FileManager.default.displayName(
          atPath: standardizedURL.path
        )
        let menuName =
          displayName.hasSuffix(".app")
          ? (displayName as NSString).deletingPathExtension
          : displayName
        return OpenWithApplication(
          url: standardizedURL,
          name: menuName,
          icon: NSWorkspace.shared.icon(forFile: standardizedURL.path),
          isDefault: key == defaultApplicationKey
        )
      }
    applications.sort {
      if $0.isDefault != $1.isDefault {
        return $0.isDefault
      }
      return $0.name.localizedStandardCompare($1.name)
        == .orderedAscending
    }
    return applications
  }

  private var accessibilityValue: String {
    var parts = [resolvedPresentation.kindDescription]
    if isRunning {
      parts.append("running")
    }
    if !resolvedPresentation.isAvailable {
      parts.append("not available")
    }
    if isQuickLaunchSelected,
      let quickLaunchResultPosition,
      quickLaunchResultCount > 0
    {
      parts.append("selected")
      parts.append(
        "\(quickLaunchResultPosition) of \(quickLaunchResultCount)"
      )
    }
    return parts.joined(separator: ", ")
  }

  private var accessibilityHint: String {
    if item.smartStackSource == .recentFiles {
      return "Shows documents opened through FreeDock."
    }
    if item.smartStackSource == .downloads {
      return "Shows items in the Downloads folder."
    }

    switch item.kind {
    case .folder:
      return "Shows this folder’s contents."
    case .application:
      return
        "Opens the application. Use the context menu or VoiceOver Actions to show windows, choose files, rename, or remove it."
    case .document:
      return "Opens the document in its default application."
    case .separator:
      return ""
    case .trash:
      return
        "Opens Trash. Drop files here to move them to Trash, or use the context menu to empty it."
    }
  }

  private func activate() {
    TooltipManager.shared.hide()
    if item.kind == .application {
      onApplicationHoverChanged(false, screenRect)
    }
    bounce()
    onActivate(screenRect)
  }

  private func updateHover(_ hovering: Bool) {
    guard isHovering != hovering else { return }
    guard !hovering || !isInteractionSuspended else { return }
    if hovering {
      isHovering = true
      hoveredItem = item.id
      NSCursor.pointingHand.push()
      TooltipManager.shared.show(
        windowPreviewTooltipText,
        at: tooltipAnchor,
        orientation: orientation
      )
    } else {
      isHovering = false
      if hoveredItem == item.id {
        hoveredItem = nil
      }
      NSCursor.pop()
      TooltipManager.shared.hide()
    }

    if item.kind == .application {
      onApplicationHoverChanged(
        hovering && isRunning,
        screenRect
      )
    }
  }

  private var tooltipAnchor: NSRect {
    let expansion = CGFloat(iconSize) * (max(1, tooltipMagnification) - 1)
    if orientation == .horizontal {
      return NSRect(
        x: screenRect.minX - expansion / 2, y: screenRect.minY,
        width: screenRect.width + expansion, height: screenRect.height + expansion)
    }
    return screenRect.insetBy(dx: -expansion / 2, dy: -expansion / 2)
  }

  private var windowPreviewTooltipText: String {
    guard item.kind == .application,
      isRunning
    else {
      return resolvedPresentation.displayName
    }
    if !isWindowPreviewAccessibilityTrusted() {
      return DockApplicationHoverTooltip.text(
        displayName: resolvedPresentation.displayName,
        isWindowSwitchingEnabled: false,
        isThumbnailCaptureEnabled: false
      )
    }
    return DockApplicationHoverTooltip.text(
      displayName: resolvedPresentation.displayName,
      isWindowSwitchingEnabled: true,
      isThumbnailCaptureEnabled:
        isWindowPreviewScreenCaptureTrusted()
    )
  }

  private func refreshPresentation() {
    presentation = DockItemPresentation.resolve(item)
  }

  private func bounce() {
    guard !reduceMotion, !bouncing else { return }
    bouncing = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
      withAnimation(.spring()) {
        bouncing = false
      }
    }
  }

  private func performApplicationAction(
    _ action: DockApplicationAction,
    bundleID: String
  ) {
    let result = DockApplicationActionController().perform(
      action,
      forBundleIdentifier: bundleID
    )
    if !result.sentRequest || !result.allRequestsAccepted {
      NSSound.beep()
    }
  }

  private func updateFolderPresentation(
    _ presentation: FolderStackOptions.Presentation
  ) {
    var options = resolvedFolderOptions
    options.presentation = presentation
    onFolderOptionsChanged(options)
  }

  private func updateFolderSortOrder(
    _ sortOrder: FolderStackOptions.SortOrder
  ) {
    var options = resolvedFolderOptions
    options.sortOrder = sortOrder
    onFolderOptionsChanged(options)
  }

  private func showInFinder() {
    guard let fileURL = item.fileURL else { return }
    NSWorkspace.shared.activateFileViewerSelecting([
      fileURL
    ])
  }

  private func copyPath() {
    guard let fileURL = item.fileURL else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(fileURL.path, forType: .string)
  }
}

private struct OpenWithMenuContents: View {
  let load: () -> [OpenWithApplication]
  let open: (URL) -> Void
  @State private var applications: [OpenWithApplication] = []
  @State private var loaded = false
  var body: some View {
    Group {
      if applications.isEmpty {
        Text(loaded ? "No compatible applications" : "Finding applications…")
      }
      ForEach(applications, id: \.url) { application in
        Button {
          open(application.url)
        } label: {
          Label {
            Text(application.name)
          } icon: {
            Image(nsImage: application.icon)
          }
        }
      }
    }
    .task {
      guard !loaded else { return }
      await Task.yield()
      guard !Task.isCancelled else { return }
      applications = load()
      loaded = true
    }
  }
}

private struct OpenWithApplication {
  let url: URL
  let name: String
  let icon: NSImage
  let isDefault: Bool
}
