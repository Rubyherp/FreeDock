import SwiftUI
import UniformTypeIdentifiers

struct DockContentView: View {
  static let dockItemType = UTType.freeDockItem

  /// Pointer samples are only worth recording when they can change the layout:
  /// magnification reads the pointer for its scale, and Quick Launch reads it
  /// for its hover affordances. Everything else would pay a full dock rebuild
  /// per mouse move for a value nothing consumes.
  static func tracksPointer(magnificationEnabled: Bool, quickLaunchPresented: Bool) -> Bool {
    magnificationEnabled || quickLaunchPresented
  }

  @ObservedObject var panel: DockPanel
  let profileID: UUID
  @Binding var items: [DockItem]
  let orientation: Orientation
  @ObservedObject var state: DockState
  @ObservedObject var itemDragCoordinator: DockItemDragCoordinator
  @ObservedObject var applicationMonitor = RunningAppMonitor.shared
  let actions: DockContentActions
  @Environment(\.accessibilityReduceMotion) var reduceMotion

  var iconSize: Double {
    state.iconSize
  }

  @State var isTargeted = false
  @State var dropPulse = false
  @State var displayedItems: [DockItem]?
  @State var hoveredItem: UUID?
  @State var pointerLocation: CGPoint?
  @State var itemScreenRects: [UUID: CGRect] = [:]
  @State var dropTargetItem: UUID?
  @State var applicationFileDropTargetItem: UUID?
  @State var applicationFileDropPresentation: ApplicationFileDropPresentation?
  @State var applicationFileDropURLs: [URL]?
  @State var applicationFileDropPreflightID: UUID?
  @State var springLoadWork: DispatchWorkItem?
  @State var folderDropCopies = false
  @State var trailingTargeted = false
  @State var panelFileDropTargeted = false
  @State var externalFileDropClaimState =
    DockExternalFileDropClaimState()
  @State var externalFileDropInteractionToken: UUID?
  @State var externalFileDropExpiryWorkItem: DispatchWorkItem?
  @State var quickLaunchQuery = ""
  @State var quickLaunchSelection = QuickLaunchSelection()
  @State var dynamicApplicationItems: [DockItem] = []
  @State var visibleScreenSize =
    NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 800)

  var currentItems: [DockItem] {
    displayedItems ?? items
  }

  var presentedItems: [DockItem] {
    if state.isQuickLaunchPresented, let crossDockItems = state.quickLaunchItems {
      return crossDockItems
    }
    return currentItems + dynamicApplicationItems
  }

  var resizableItemCount: Int {
    DockResizeGestureMath.resizableItemCount(in: presentedItems)
  }

  var suspendHoverEffects: Bool {
    panel.isUserResizing || itemDragCoordinator.activeSession != nil || isTargeted
      || applicationFileDropTargetItem != nil || externalFileDropClaimState.isOperationInProgress
  }

  var quickLaunchResults: [QuickLaunchSearchResult] {
    QuickLaunchSearch.results(
      in: presentedItems,
      matching: quickLaunchQuery
    )
  }

  var quickLaunchResultsInDockOrder: [QuickLaunchSearchResult] {
    quickLaunchResults.sorted { $0.dockIndex < $1.dockIndex }
  }

  var matchingItemIDs: Set<DockItem.ID> {
    Set(quickLaunchResults.map(\.id))
  }

  var selectedQuickLaunchItemID: DockItem.ID? {
    quickLaunchSelection.selectedItemID
  }

  /// Everything a single dock cell needs from the current Quick Launch pass,
  /// derived once per body pass.
  ///
  /// `body` re-runs on every pointer sample while magnification is on, so the
  /// scan must happen here and never inside a cell: reading the result array (or
  /// a `Set` rebuilt from it) per cell turned one rebuild into n searches plus a
  /// sort, each normalising every path and label. Cells now only do a dictionary
  /// or set lookup, and nothing is scanned at all while Quick Launch is closed.
  struct QuickLaunchCellContext {
    static let closed = QuickLaunchCellContext()

    private let matchingIDs: Set<DockItem.ID>
    private let positionByID: [DockItem.ID: Int]
    let resultCount: Int

    private init(
      matchingIDs: Set<DockItem.ID> = [],
      positionByID: [DockItem.ID: Int] = [:],
      resultCount: Int = 0
    ) {
      self.matchingIDs = matchingIDs
      self.positionByID = positionByID
      self.resultCount = resultCount
    }

    init(results: [QuickLaunchSearchResult]) {
      var matchingIDs = Set<DockItem.ID>()
      var positionByID: [DockItem.ID: Int] = [:]
      matchingIDs.reserveCapacity(results.count)
      positionByID.reserveCapacity(results.count)
      for result in results {
        matchingIDs.insert(result.id)
      }
      // Positions follow Quick Launch's own order, and the first match wins —
      // exactly what `firstIndex(where:)` over the dock-ordered results gave
      // each cell before.
      let dockOrder = results.sorted { $0.dockIndex < $1.dockIndex }
      for (offset, result) in dockOrder.enumerated() {
        guard positionByID[result.id] == nil else { continue }
        positionByID[result.id] = offset + 1
      }
      self.matchingIDs = matchingIDs
      self.positionByID = positionByID
      self.resultCount = results.count
    }

    func isMatching(_ itemID: DockItem.ID) -> Bool {
      matchingIDs.contains(itemID)
    }

    func position(for itemID: DockItem.ID) -> Int? {
      positionByID[itemID]
    }
  }

  /// One Quick Launch scan per body pass when it is open, none when it is not:
  /// the closed dock draws nothing Quick Launch owns, so its maps stay empty.
  var quickLaunchCellContext: QuickLaunchCellContext {
    guard state.isQuickLaunchPresented else { return .closed }
    return QuickLaunchCellContext(results: quickLaunchResults)
  }

  var surfaceCornerRadius: CGFloat {
    CGFloat(state.cornerRadius)
  }

  var configuredMagnificationHeadroom: CGFloat {
    guard state.magnificationEnabled else { return 10 }
    return max(10, iconSize * (state.magnification - 1 + 0.04))
  }

  var magnificationHeadroom: CGFloat {
    state.isQuickLaunchPresented
      ? 10
      : configuredMagnificationHeadroom
  }

  var chromeColor: Color {
    switch state.appearance {
    case .glass:
      return .primary
    case .light:
      return .black
    case .dark:
      return .white
    }
  }

  var tracksPointerLocation: Bool {
    Self.tracksPointer(
      magnificationEnabled: state.magnificationEnabled,
      quickLaunchPresented: state.isQuickLaunchPresented
    )
  }

  /// Records a pointer sample only while something consumes it, and clears the
  /// stored value otherwise so a stale location can never leave an item
  /// magnified after magnification is switched off.
  func updatePointerLocation(_ location: CGPoint?) {
    guard tracksPointerLocation else {
      guard pointerLocation != nil else { return }
      pointerLocation = nil
      return
    }
    guard location != pointerLocation else { return }
    pointerLocation = location
  }

  var body: some View {
    dockLayout
      .background(
        DockPointerTracker { location in
          updatePointerLocation(location)
        }
      )
      .onChange(of: tracksPointerLocation) { isTracking in
        if !isTracking, pointerLocation != nil { pointerLocation = nil }
      }
      .transaction { transaction in
        if suspendHoverEffects { transaction.disablesAnimations = true }
      }
      .onReceive(
        NotificationCenter.default.publisher(
          for: NSWindow.didChangeScreenNotification, object: panel)
      ) { _ in
        visibleScreenSize = (panel.screen ?? NSScreen.main)?.visibleFrame.size ?? visibleScreenSize
      }
      .onChange(of: visibleScreenSize) { _ in
        DispatchQueue.main.async {
          panel.resizeToFitContent()
          panel.clampToVisibleFrame()
        }
      }
      .onReceive(
        NotificationCenter.default.publisher(
          for: NSApplication.didChangeScreenParametersNotification)
      ) { _ in
        visibleScreenSize = (panel.screen ?? NSScreen.main)?.visibleFrame.size ?? visibleScreenSize
      }
      .contentShape(Rectangle())
      .onHover { hovering in
        if !hovering { hoveredItem = nil }
      }
      .onDrop(
        of: [.fileURL, Self.dockItemType],
        delegate: DockShelfDropDelegate(
          isEnabled: !state.isQuickLaunchPresented,
          isTargeted: $isTargeted,
          itemDelegate: itemDropDelegate(destination: .trailing, isTargeted: $isTargeted),
          onFileDrop: handleFileDrop
        )
      )
      .onChange(of: suspendHoverEffects) { suspended in
        if suspended {
          hoveredItem = nil
          TooltipManager.shared.hide()
          actions.onDismissWindowPreview()
        } else {
          refreshDynamicApplications()
        }
      }
      .onChange(of: state.iconSize) { _ in hoveredItem = nil }
      .onChange(of: isTargeted) { targeted in
        updateDropPulse(targeted)
        updateExternalFileDropTargeting(targeted)
      }
      .onAppear {
        panel.externalFileDropTargetingChanged = { targeted in
          panelFileDropTargeted = targeted
        }
        panel.fileDragSessionEnded = {
          finishExternalFileDragSession()
        }
        visibleScreenSize = (panel.screen ?? NSScreen.main)?.visibleFrame.size ?? visibleScreenSize
        displayedItems = items
        refreshDynamicApplications(pinnedItems: items)
        if state.isQuickLaunchPresented {
          resetQuickLaunch()
        }
      }
      .onChange(of: items) {
        displayedItems = $0
        refreshDynamicApplications(pinnedItems: $0)
        reconcileQuickLaunchSelection()
      }
      .onChange(of: itemDragCoordinator.contentRevision) { _ in
        if reduceMotion {
          displayedItems = items
        } else {
          withAnimation(
            .spring(
              response: 0.3,
              dampingFraction: 0.74
            )
          ) {
            displayedItems = items
          }
        }
        reconcileQuickLaunchSelection()
      }
      .onChange(of: applicationMonitor.recentApplications) { _ in
        refreshDynamicApplications()
      }
      .onChange(of: applicationMonitor.runningBundleIDs) { _ in
        refreshDynamicApplications()
      }
      .onChange(of: state.showDynamicApplications) { _ in
        refreshDynamicApplications()
      }
      .onChange(of: state.dynamicApplicationLimit) { _ in
        refreshDynamicApplications()
      }
      .onChange(of: state.quickLaunchFocusGeneration) { _ in
        resetQuickLaunch()
      }
      .onChange(of: quickLaunchQuery) { _ in
        reconcileQuickLaunchSelection()
      }
      .onChange(of: hoveredItem) { itemID in
        updateQuickLaunchSelectionFromHover(itemID)
      }
      .onDisappear {
        actions.onDismissWindowPreview()
        tearDownExternalFileDropInteraction()
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel("\(state.name) dock")
      .contextMenu {
        Button("Add Files or Folders…") {
          actions.onAddItemsRequested()
        }
        Menu("Add Stack") {
          Button("Recent Files") {
            actions.onAddSmartStackRequested(.recentFiles)
          }
          .disabled(!canAddSmartStack(.recentFiles))

          Button("Downloads") {
            actions.onAddSmartStackRequested(.downloads)
          }
          .disabled(!canAddSmartStack(.downloads))
        }
        Divider()
        Button("Add Separator") {
          var updated = displayedItems ?? items
          updated.append(.separator())
          commitItems(updated)
        }
      }
  }

  @ViewBuilder
  var dockLayout: some View {
    if state.isQuickLaunchPresented {
      quickLaunchDockLayout
    } else if orientation == .horizontal {
      HStack(spacing: state.itemSpacing) {
        dockMoveHandle
        shelfItems
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 7)
      .background(dockSurface)
      .overlay(dropZoneHighlight)
      .overlay(alignment: .trailing) {
        resizeHandleOverlay
      }
      .padding(.top, magnificationHeadroom)
    } else {
      VStack(spacing: state.itemSpacing) {
        dockMoveHandle
        shelfItems
      }
      .padding(.horizontal, 7)
      .padding(.vertical, 8)
      .background(dockSurface)
      .overlay(dropZoneHighlight)
      .overlay(alignment: .bottom) {
        resizeHandleOverlay
      }
      .padding(.horizontal, magnificationHeadroom * 0.52)
    }
  }

  var shelfItems: some View {
    let available =
      (orientation == .horizontal ? visibleScreenSize.width : visibleScreenSize.height) - 80
    let layout = DockShelfLayout(
      items: currentItems, dynamicItems: dynamicApplicationItems,
      iconSize: iconSize, spacing: state.itemSpacing, orientation: orientation,
      availableLength: available)
    return DockShelfScrollView(
      orientation: orientation,
      viewportLength: layout.viewportLength,
      iconSize: iconSize, spacing: state.itemSpacing, headroom: magnificationHeadroom
    ) { content }
    // The shelf viewport is the largest surface in the dock, so it must accept
    // Finder drops itself; item cells keep their own, more specific targets.
    .onDrop(
      of: [Self.dockItemType, .fileURL],
      delegate: appendDropDelegate(isTargeted: $isTargeted)
    )
  }

  var dockMoveHandle: some View {
    dockHandle(
      orientation: orientation,
      horizontalFrame: (width: 16, height: iconSize + 11),
      verticalFrame: (width: iconSize + 11, height: 16),
      help: "Drag to move this dock",
      label: "Move \(state.name) dock",
      hint: "Drag to reposition the dock on this display."
    ) {
      DockDragHandleRepresentable(
        panel: panel,
        orientation: orientation
      )
    }
  }

  @ViewBuilder
  var resizeHandleOverlay: some View {
    if resizableItemCount > 0 && !panel.isPositionLocked {
      dockHandle(
        orientation: orientation,
        horizontalFrame: (width: DockShelfLayout.resizeHandleThickness, height: nil),
        verticalFrame: (width: nil, height: DockShelfLayout.resizeHandleThickness),
        help: "Drag to resize this dock",
        label: "Resize \(state.name) dock",
        value: "\(Int(iconSize.rounded())) pixel icons",
        hint: orientation == .horizontal
          ? "Drag horizontally to change icon size."
          : "Drag vertically to change icon size."
      ) {
        DockResizeHandleRepresentable(
          panel: panel,
          orientation: orientation,
          resizableItemCount: resizableItemCount
        )
      }
    }
  }

  /// Shared chrome for the dock's drag handles. Each handle swaps its long
  /// axis with the dock's orientation and keeps its own help text and
  /// accessibility description.
  @ViewBuilder
  private func dockHandle<Handle: View>(
    orientation: Orientation,
    horizontalFrame: (width: CGFloat?, height: CGFloat?),
    verticalFrame: (width: CGFloat?, height: CGFloat?),
    help: String,
    label: String,
    value: String? = nil,
    hint: String,
    @ViewBuilder handle: () -> Handle
  ) -> some View {
    let frame = orientation == .horizontal ? horizontalFrame : verticalFrame
    let chrome = handle()
      .frame(width: frame.width, height: frame.height)
      .help(help)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(label)
    if let value {
      chrome
        .accessibilityValue(value)
        .accessibilityHint(hint)
    } else {
      chrome
        .accessibilityHint(hint)
    }
  }

  @ViewBuilder
  var content: some View {
    // Derived once here and handed to every cell below: cells must never read
    // Quick Launch's results themselves, because this view is rebuilt on every
    // pointer sample.
    let quickLaunch = quickLaunchCellContext
    // The presented list folds Quick Launch over `currentItems` and the
    // dynamic apps; materialise it once per pass instead of once per cell.
    let presented = presentedItems
    let visibleItems = state.isQuickLaunchPresented ? presented : currentItems
    if presented.isEmpty {
      Group {
        if orientation == .horizontal {
          Label("Drop apps, files, or folders", systemImage: "plus.circle.fill")
            .font(.system(size: 12, weight: .semibold))
        } else {
          Image(systemName: "plus.circle")
            .font(.system(size: 20, weight: .light))
            .frame(width: iconSize + 11, height: iconSize + 11)
            .accessibilityLabel("Drop apps, files, or folders")
        }
      }
      .foregroundStyle(chromeColor.opacity(0.65))
      .padding(.horizontal, orientation == .horizontal ? 13 : 0)
      .padding(.vertical, 9)
      .background {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .fill(
            Color.accentColor.opacity(
              trailingTargeted ? 0.12 : 0
            )
          )
      }
      .overlay {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .stroke(
            Color.accentColor.opacity(
              trailingTargeted ? 0.7 : 0
            ),
            lineWidth: 1
          )
      }
      .contentShape(Rectangle())
      .onDrop(
        of: [Self.dockItemType, .fileURL],
        delegate: appendDropDelegate(isTargeted: $trailingTargeted)
      )
    } else {
      ForEach(
        Array(visibleItems.enumerated()),
        id: \.element.id
      ) { index, item in
        if item.isSeparator {
          separatorCell(item, quickLaunch: quickLaunch)
        } else {
          dockItemCell(
            item,
            at: index,
            presentedItems: presented,
            quickLaunch: quickLaunch
          )
        }
      }

      if !state.isQuickLaunchPresented && !dynamicApplicationItems.isEmpty {
        if !currentItems.isEmpty {
          DockSeparatorView(
            orientation: orientation,
            iconSize: iconSize,
            color: chromeColor
          )
          .accessibilityLabel("Recent and running applications")
        }

        ForEach(
          Array(dynamicApplicationItems.enumerated()),
          id: \.element.id
        ) { offset, item in
          dockItemCell(
            item,
            at: currentItems.count + offset,
            presentedItems: presented,
            quickLaunch: quickLaunch,
            isTransientApplication: true
          )
        }
      }

      if !state.isQuickLaunchPresented {
        Color.clear
          .frame(
            width: orientation == .horizontal ? DockShelfLayout.appendTargetLength : iconSize + 6,
            height: orientation == .horizontal ? iconSize + 6 : DockShelfLayout.appendTargetLength
          )
          .contentShape(Rectangle())
          .overlay {
            if suspendHoverEffects && !panel.isUserResizing {
              Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 25, height: 25)
                .background(Color.accentColor.opacity(0.12), in: Circle())
                .allowsHitTesting(false)
            }
            trailingDropIndicator
              .allowsHitTesting(false)
          }
          .onDrop(
            of: [Self.dockItemType, .fileURL],
            delegate: appendDropDelegate(isTargeted: $trailingTargeted)
          )
      }
    }
  }

  @ViewBuilder
  func separatorCell(
    _ item: DockItem,
    quickLaunch: QuickLaunchCellContext
  ) -> some View {
    let separator = DockSeparatorView(
      orientation: orientation,
      iconSize: iconSize,
      color: chromeColor
    )
    .contentShape(Rectangle())
    .opacity(
      state.isQuickLaunchPresented ? 0.18 : opacity(for: item, quickLaunch: quickLaunch)
    )
    .allowsHitTesting(!state.isQuickLaunchPresented)
    .accessibilityHidden(state.isQuickLaunchPresented)
    .overlay {
      dockItemDropIndicator(for: item)
        .allowsHitTesting(false)
    }
    .contextMenu {
      Button("Remove Separator", role: .destructive) {
        var updated = displayedItems ?? items
        updated.removeAll { $0.id == item.id }
        commitItems(updated)
      }
    }

    separator
      .onDrag {
        dragProvider(for: item)
      }
      .onDrop(
        of: [Self.dockItemType, .fileURL],
        delegate: DockShelfDropDelegate(
          isEnabled: !state.isQuickLaunchPresented,
          isTargeted: dropTargetBinding(for: item.id),
          itemDelegate: itemDropDelegate(
            destination: .item(item.id),
            isTargeted: dropTargetBinding(for: item.id)
          ),
          onFileDrop: handleFileDrop
        )
      )
  }

  @ViewBuilder
  func dockItemCell(
    _ item: DockItem,
    at index: Int,
    presentedItems: [DockItem],
    quickLaunch: QuickLaunchCellContext,
    isTransientApplication: Bool = false
  ) -> some View {
    let cell = DockItemView(
      item: item,
      iconSize: iconSize,
      scale: scale(for: index, in: presentedItems),
      tooltipMagnification: state.magnificationEnabled ? CGFloat(state.magnification) : 1,
      onScreenRectChanged: { rect in itemScreenRects[item.id] = rect },
      onActivate: { screenRect in
        actions.onItemActivation(item, screenRect)
      },
      onRemove: { removeItem(item) },
      isTransientApplication: isTransientApplication,
      onKeepInDock: {
        guard isTransientApplication else { return }
        var updated = displayedItems ?? items
        updated.append(item)
        commitItems(updated)
      },
      onFolderOptionsChanged: { options in
        actions.onFolderOptionsChanged(item.id, options)
      },
      hasRecentFiles: actions.hasRecentFiles,
      onClearRecentFilesRequested: actions.onClearRecentFilesRequested,
      onOpenDocumentWithApplication: { applicationURL in
        actions.onOpenDocumentWithApplication(item, applicationURL)
      },
      onChooseFilesForApplication: {
        actions.onChooseFilesForApplication(item)
      },
      onEmptyTrashRequested: actions.onEmptyTrashRequested,
      onRenameRequested: { actions.onRenameItemRequested(item) },
      onChooseCustomIconRequested: {
        actions.onChooseCustomIconRequested(item)
      },
      onRestoreOriginalIconRequested: {
        actions.onRestoreOriginalIconRequested(item)
      },
      onApplicationHoverChanged: { hovering, screenRect in
        actions.onApplicationHoverChanged(
          item,
          screenRect,
          hovering
        )
      },
      onShowApplicationWindows: { screenRect in
        actions.onShowApplicationWindows(item, screenRect)
      },
      onEnableWindowThumbnails:
        actions.onEnableWindowThumbnails,
      isWindowPreviewAccessibilityTrusted:
        actions.isWindowPreviewAccessibilityTrusted,
      isWindowPreviewScreenCaptureTrusted:
        actions.isWindowPreviewScreenCaptureTrusted,
      isRunning: item.resolvedBundleID.map {
        applicationMonitor.runningBundleIDs.contains($0)
      } ?? false,
      isInteractionSuspended: suspendHoverEffects,
      hoveredItem: $hoveredItem,
      orientation: orientation,
      showRunningIndicator: state.showRunningIndicators,
      indicatorColor: chromeColor,
      isQuickLaunchSelected: state.isQuickLaunchPresented
        && selectedQuickLaunchItemID == item.id,
      quickLaunchResultPosition: quickLaunch.position(for: item.id),
      quickLaunchResultCount: quickLaunch.resultCount
    )
    // The cell keeps its unmagnified slot: a width that follows the scale makes
    // every pointer move re-layout the row, and pushes the dock's end around.
    .frame(
      width: iconSize + 9,
      height: iconSize + 11
    )
    .opacity(opacity(for: item, quickLaunch: quickLaunch))
    .allowsHitTesting(
      !state.isQuickLaunchPresented
        || quickLaunch.isMatching(item.id)
    )
    .accessibilityHidden(
      state.isQuickLaunchPresented
        && !quickLaunch.isMatching(item.id)
    )
    .overlay {
      dockItemOverlay(for: item)
        .allowsHitTesting(false)
    }
    .scaleEffect(
      selectedQuickLaunchItemID == item.id
        && state.isQuickLaunchPresented
        && !reduceMotion
        ? 1.03
        : 1
    )
    .animation(
      reduceMotion ? nil : .easeOut(duration: 0.12),
      value: selectedQuickLaunchItemID
    )

    if isTransientApplication {
      applicationFileDropTarget(cell, for: item)
    } else if item.kind == .trash {
      applicationFileDropTarget(
        cell.onDrop(
          of: [Self.dockItemType],
          delegate: itemDropDelegate(
            destination: .trash(item.id),
            isTargeted: dropTargetBinding(for: item.id)
          )
        ),
        for: item
      )
    } else {
      let interactiveCell =
        cell
        .onDrag {
          dragProvider(for: item)
        } preview: {
          Image(
            nsImage: DockItemPresentation.resolve(item).icon
          )
          .resizable()
          .frame(width: iconSize, height: iconSize)
          .opacity(0.85)
        }
        .onDrop(
          of: [Self.dockItemType],
          delegate: itemDropDelegate(
            destination: .item(item.id),
            isTargeted: dropTargetBinding(for: item.id)
          )
        )

      applicationFileDropTarget(interactiveCell, for: item)
    }
  }

  func refreshDynamicApplications(
    pinnedItems: [DockItem]? = nil
  ) {
    guard !suspendHoverEffects else { return }
    let updated: [DockItem] =
      if state.showDynamicApplications {
        DynamicApplicationSectionPlanner.items(
          records: applicationMonitor.recentApplications,
          runningBundleIDs: applicationMonitor.runningBundleIDs,
          pinnedItems: pinnedItems ?? currentItems,
          limit: state.dynamicApplicationLimit
        )
      } else {
        []
      }
    let needsResize = updated.count != dynamicApplicationItems.count
    dynamicApplicationItems = updated
    if needsResize {
      DispatchQueue.main.async {
        panel.resizeToFitContent()
      }
    }
    reconcileQuickLaunchSelection()
  }

  @ViewBuilder
  func applicationFileDropTarget<Content: View>(
    _ content: Content,
    for item: DockItem
  ) -> some View {
    if canTargetApplicationFileDrop(item) {
      content.onDrop(
        of: [.fileURL],
        delegate: DockApplicationFileDropDelegate(
          isEnabled: itemDragCoordinator.activeSession == nil
            && !externalFileDropClaimState
              .isOperationInProgress,
          isRejected: applicationFileDropTargetItem == item.id
            && applicationFileDropPresentation == .rejected,
          movesFiles: item.kind == .folder,
          onEntered: { providers in
            beginApplicationFileDropPreflight(
              providers,
              onto: item
            )
          },
          onExited: {
            endApplicationFileDropPreflight(
              itemID: item.id
            )
          },
          onClaim: {
            claimApplicationFileDrop(itemID: item.id)
          },
          onPerform: { providers, operationID in
            handleApplicationFileDrop(
              providers,
              onto: item,
              operationID: operationID
            )
          }
        )
      )
    } else {
      content
    }
  }

  struct DockSeparatorView: View {
    let orientation: Orientation
    let iconSize: Double
    let color: Color

    var body: some View {
      ZStack {
        Capsule()
          .fill(color.opacity(0.16))
          .frame(
            width: orientation == .horizontal ? 1 : iconSize * 0.54,
            height: orientation == .horizontal ? iconSize * 0.54 : 1
          )
      }
      .frame(
        width: orientation == .horizontal ? 8 : iconSize + 4,
        height: orientation == .horizontal ? iconSize + 4 : 8
      )
    }
  }

  func scale(for index: Int, in items: [DockItem]) -> CGFloat {
    guard !suspendHoverEffects, !state.isQuickLaunchPresented,
      state.magnificationEnabled,
      let pointerLocation, items.indices.contains(index),
      let rect = itemScreenRects[items[index].id], !rect.isEmpty
    else {
      return 1.0
    }

    let distance =
      orientation == .horizontal ? pointerLocation.x - rect.midX : pointerLocation.y - rect.midY
    return DockMagnification.scale(
      distance: distance, iconSize: iconSize, peak: state.magnification)
  }

  func opacity(
    for item: DockItem,
    quickLaunch: QuickLaunchCellContext
  ) -> Double {
    if state.isQuickLaunchPresented {
      return quickLaunch.isMatching(item.id) ? 1 : 0.27
    }
    return itemDragCoordinator.isDragging(
      itemID: item.id,
      from: panel.dockID
    ) ? 0.4 : 1
  }

  @ViewBuilder
  func dockItemOverlay(for item: DockItem) -> some View {
    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    if applicationFileDropTargetItem == item.id,
      applicationFileDropPresentation != .pin
    {
      let isRejected = applicationFileDropPresentation == .rejected
      let isChecking = applicationFileDropPresentation == .checking
      let highlightColor: Color =
        isRejected
        ? .red
        : (isChecking ? .gray : .accentColor)
      let badgeSymbol =
        isRejected
        ? "xmark"
        : (isChecking
          ? "ellipsis"
          : (applicationFileDropPresentation == .trash
            ? "trash.fill"
            : "arrow.up.forward"))

      shape
        .fill(highlightColor.opacity(0.18))
        .padding(1)
      shape
        .strokeBorder(highlightColor, lineWidth: 2)
        .padding(1.5)
        .shadow(
          color: highlightColor.opacity(0.32),
          radius: 6
        )
      Image(systemName: badgeSymbol)
        .font(.system(size: 8, weight: .bold))
        .foregroundStyle(.white)
        .frame(width: 16, height: 16)
        .background(highlightColor, in: Circle())
        .overlay {
          Circle()
            .strokeBorder(.white.opacity(0.55), lineWidth: 0.75)
        }
        .frame(
          maxWidth: .infinity,
          maxHeight: .infinity,
          alignment: .bottomTrailing
        )
        .padding(2)
        .accessibilityHidden(true)
    } else if state.isQuickLaunchPresented,
      selectedQuickLaunchItemID == item.id
    {
      shape
        .fill(Color.accentColor.opacity(0.16))
        .padding(1)
      shape
        .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75)
        .padding(1.5)
      shape
        .strokeBorder(Color.accentColor.opacity(0.68), lineWidth: 1)
        .padding(2.5)
        .shadow(
          color: Color.accentColor.opacity(0.18),
          radius: 5
        )
    } else {
      dockItemDropIndicator(for: item)
    }
  }

  @ViewBuilder
  func dockItemDropIndicator(for item: DockItem) -> some View {
    if dropTargetItem == item.id {
      if item.kind == .trash {
        let shape = RoundedRectangle(
          cornerRadius: 12,
          style: .continuous
        )
        shape
          .fill(Color.red.opacity(0.18))
          .padding(1)
        shape
          .strokeBorder(Color.red, lineWidth: 2)
          .padding(1.5)
          .shadow(color: Color.red.opacity(0.3), radius: 6)
        Image(systemName: "minus")
          .font(.system(size: 8, weight: .bold))
          .foregroundStyle(.white)
          .frame(width: 16, height: 16)
          .background(Color.red, in: Circle())
          .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .bottomTrailing
          )
          .padding(2)
          .accessibilityHidden(true)
      } else if orientation == .horizontal {
        Capsule()
          .fill(Color.accentColor)
          .frame(
            width: 3,
            height: max(22, iconSize * 0.64)
          )
          .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: dropsAfter(item) ? .trailing : .leading
          )
          .shadow(
            color: Color.accentColor.opacity(0.35),
            radius: 3
          )
      } else {
        Capsule()
          .fill(Color.accentColor)
          .frame(
            width: max(22, iconSize * 0.64),
            height: 3
          )
          .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: dropsAfter(item) ? .bottom : .top
          )
          .shadow(
            color: Color.accentColor.opacity(0.35),
            radius: 3
          )
      }
    }
  }

  @ViewBuilder
  var trailingDropIndicator: some View {
    if trailingTargeted {
      if orientation == .horizontal {
        Capsule()
          .fill(Color.accentColor)
          .frame(
            width: 3,
            height: max(22, iconSize * 0.64)
          )
      } else {
        Capsule()
          .fill(Color.accentColor)
          .frame(
            width: max(22, iconSize * 0.64),
            height: 3
          )
      }
    }
  }

  func dropsAfter(_ targetItem: DockItem) -> Bool {
    guard let session = itemDragCoordinator.activeSession,
      session.sourceDockID == panel.dockID,
      let sourceIndex = currentItems.firstIndex(where: {
        $0.id == session.itemID
      }),
      let targetIndex = currentItems.firstIndex(where: {
        $0.id == targetItem.id
      })
    else {
      return false
    }
    return sourceIndex < targetIndex
  }

  var dropZoneHighlight: some View {
    RoundedRectangle(cornerRadius: surfaceCornerRadius)
      .stroke(
        showsDockWideFileDropHighlight
          ? Color.accentColor.opacity(dropPulse ? 1.0 : 0.55)
          : Color.clear,
        lineWidth: 2
      )
      .shadow(
        color: showsDockWideFileDropHighlight
          ? Color.accentColor.opacity(dropPulse ? 0.35 : 0.12)
          : Color.clear,
        radius: dropPulse ? 7 : 2
      )
      .allowsHitTesting(false)
  }

  var showsDockWideFileDropHighlight: Bool {
    guard !externalFileDropClaimState.isOperationInProgress
    else {
      return false
    }
    if applicationFileDropTargetItem != nil {
      return applicationFileDropPresentation == .pin
    }
    return isTargeted || panelFileDropTargeted
  }

  func updateDropPulse(_ targeted: Bool) {
    // A steady target is easier to aim at than an indefinitely pulsing shelf.
    dropPulse = targeted
  }

  func removeItem(_ item: DockItem) {
    var updatedItems = displayedItems ?? items
    updatedItems.removeAll(where: { $0.id == item.id })
    if reduceMotion {
      displayedItems = updatedItems
    } else {
      withAnimation { displayedItems = updatedItems }
    }
    items = updatedItems
  }

  func commitItems(_ updatedItems: [DockItem]) {
    displayedItems = updatedItems
    items = updatedItems
  }

  func canAddSmartStack(_ source: SmartStackSource) -> Bool {
    DockItemPlanner.planAdding(
      smartStack: source,
      to: currentItems
    ).addedCount > 0
  }
}

@MainActor
struct DockItemDropDelegate: DropDelegate {
  let profileID: UUID
  let targetDockID: UUID
  let destination: DockItemTransferDestination
  let coordinator: DockItemDragCoordinator
  let isEnabled: Bool
  @Binding var isTargeted: Bool
  let onTransfer:
    @MainActor (
      DockItemDragSession,
      DockItemTransferDestination,
      DockItemTransferOperation
    ) -> Bool

  func validateDrop(info: DropInfo) -> Bool {
    canAccept(info)
  }

  func dropEntered(info: DropInfo) {
    isTargeted = canAccept(info)
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard canAccept(info),
      let session = coordinator.activeSession
    else {
      return DropProposal(operation: .forbidden)
    }
    return DropProposal(
      operation: transferOperation(for: session) == .copy
        ? .copy
        : .move
    )
  }

  func dropExited(info _: DropInfo) {
    isTargeted = false
  }

  func performDrop(info: DropInfo) -> Bool {
    guard canAccept(info),
      let expectedSession = coordinator.activeSession,
      let provider = info.itemProviders(
        for: [UTType.freeDockItem]
      ).first
    else {
      isTargeted = false
      return false
    }

    let operation = transferOperation(for: expectedSession)
    isTargeted = false
    guard coordinator.claimDrop(sessionID: expectedSession.id) else { return true }
    coordinator.loadSession(from: provider) { payload in
      guard coordinator.activeSession == expectedSession else { return }
      guard let payload, payload == expectedSession else {
        coordinator.finish(sessionID: expectedSession.id)
        return
      }
      _ = onTransfer(payload, destination, operation)
      coordinator.finish(sessionID: expectedSession.id)
    }
    return true
  }

  func canAccept(_ info: DropInfo) -> Bool {
    isEnabled
      && info.hasItemsConforming(to: [UTType.freeDockItem])
      && coordinator.activeSession?.profileID == profileID
  }

  func transferOperation(
    for session: DockItemDragSession
  ) -> DockItemTransferOperation {
    guard session.sourceDockID != targetDockID else {
      return .move
    }
    return NSEvent.modifierFlags.contains(.option) ? .copy : .move
  }
}

struct DockApplicationFileDropDelegate: DropDelegate {
  let isEnabled: Bool
  let isRejected: Bool
  var movesFiles = false
  let onEntered: @MainActor ([NSItemProvider]) -> Void
  let onExited: @MainActor () -> Void
  let onClaim: @MainActor () -> UUID
  let onPerform: @MainActor ([NSItemProvider], UUID) -> Bool

  func validateDrop(info: DropInfo) -> Bool {
    canAccept(info)
  }

  func dropEntered(info: DropInfo) {
    guard canAccept(info) else { return }
    onEntered(info.itemProviders(for: [.fileURL]))
  }

  func dropExited(info _: DropInfo) {
    onExited()
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard canAccept(info), !isRejected else {
      return DropProposal(operation: .forbidden)
    }
    return DropProposal(
      operation: movesFiles && !NSEvent.modifierFlags.contains(.option) ? .move : .copy)
  }

  func performDrop(info: DropInfo) -> Bool {
    guard canAccept(info) else {
      onExited()
      return false
    }

    let providers = info.itemProviders(for: [.fileURL])
    guard !providers.isEmpty else {
      onExited()
      return false
    }

    let operationID = onClaim()
    return onPerform(providers, operationID)
  }

  func canAccept(_ info: DropInfo) -> Bool {
    isEnabled
      && info.hasItemsConforming(to: [.fileURL])
  }
}

enum ApplicationFileDropPresentation: Equatable {
  case checking
  case open
  case pin
  case trash
  case rejected
}

struct OrderedFileDropLoadResult: Sendable {
  let urls: [URL]
  let failedInputIndices: [Int]
}

final class OrderedFileDropAccumulator: @unchecked Sendable {
  let lock = NSLock()
  var results: [URL?]
  var completedIndices = Set<Int>()
  var remaining: Int

  init(count: Int) {
    results = Array(repeating: nil, count: count)
    remaining = count
  }

  func store(
    _ url: URL?,
    at index: Int
  ) -> OrderedFileDropLoadResult? {
    lock.lock()
    defer { lock.unlock() }

    guard remaining > 0,
      results.indices.contains(index),
      completedIndices.insert(index).inserted
    else {
      return nil
    }
    results[index] = url
    remaining -= 1
    guard remaining == 0 else { return nil }

    return OrderedFileDropLoadResult(
      urls: results.compactMap { $0 },
      failedInputIndices: results.indices.filter {
        results[$0] == nil
      }
    )
  }
}
