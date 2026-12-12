import Cocoa
import OSLog
import SwiftUI

private final class DockHostingView<Content: View>: NSHostingView<Content> {
  override var mouseDownCanMoveWindow: Bool { false }

  override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
    true
  }
}

class DockPanel: NSPanel, NSWindowDelegate, ObservableObject {
  let dockID: UUID
  var onQuickLaunchClose: (() -> Void)?
  var dockOrientation: Orientation = .horizontal
  var autoHideDelay: TimeInterval = 1
  var revealDelay: TimeInterval = 0.15
  var hideInFullscreen = false {
    didSet {
      collectionBehavior = visibleCollectionBehavior
      guard oldValue != hideInFullscreen else { return }
      // Turning the setting off has to bring the dock back at once, turning it on
      // has to hide a dock that is already sitting over a fullscreen space.
      updateFullscreenVisibility()
    }
  }
  // `nonisolated(unsafe)` only so `deinit` can uninstall the taps it owns; every
  // read and write still happens on the main actor.
  nonisolated(unsafe) private var edgeMouseMonitor: Any?
  nonisolated(unsafe) private var localEdgeMouseMonitor: Any?
  nonisolated(unsafe) private var spaceChangeObserver: NSObjectProtocol?
  nonisolated(unsafe) private var screenParametersObserver: NSObjectProtocol?
  private var delayedReveal: DispatchWorkItem?
  var allowedAutoHideEdges = Set(DockScreenEdge.allCases)
  var autoHideWhenDocked = true {
    didSet {
      guard oldValue != autoHideWhenDocked else { return }
      if autoHideWhenDocked {
        updateAutoHideEdge()
      } else {
        autoHideEdge = nil
        cancelAutoHide()
        shownFrame = nil
      }
    }
  }
  weak var dockDelegate: DockPanelDelegate?
  @Published private(set) var isPositionLocked = false
  @Published private(set) var isUserResizing = false
  private weak var hostingView: NSView?
  private var hideWorkItem: DispatchWorkItem?
  private var revealCompletionWorkItem: DispatchWorkItem?
  private var autoHideEdge: DockScreenEdge?
  private var shownFrame: NSRect?
  /// Edge tracking is only useful while the dock is hidden, so the monitors are
  /// installed while this is true and removed as soon as it is false.
  private var isAutoHidden = false {
    didSet {
      guard oldValue != isAutoHidden else { return }
      if isAutoHidden { installEdgeTracking() } else { removeEdgeTracking() }
    }
  }
  private var isAutoHideRevealInProgress = false
  private var isUserMovingWindow = false
  private var moveCompletionWorkItem: DispatchWorkItem?
  private var transientInteractionTokens = Set<UUID>()
  private var menuInteractionTokens: [ObjectIdentifier: UUID] = [:]
  private var resizeInteractionTokens = Set<UUID>()
  private var resizeReferenceFrame: NSRect?
  private var resizeReferenceEdge: DockScreenEdge?
  private var quickLaunchKeyModeEnabled = false
  /// True while a fullscreen space owns this panel's screen and the panel has
  /// been ordered out on that space's behalf.
  private var isFullscreenHidden = false
  /// Whether the panel was on screen when it stepped aside, so it only comes
  /// back if it was showing before the fullscreen space took over.
  private var wasVisibleBeforeFullscreenHide = false
  /// Set by `tearDown()`; late notifications must not order a closed panel out.
  private var isTornDown = false

  /// The behaviour the panel keeps whenever it is not explicitly hidden for a
  /// fullscreen space. `fullScreenAuxiliary` is what lets the dock join a
  /// fullscreen space; dropping it keeps the panel off that space entirely.
  private var visibleCollectionBehavior: NSWindow.CollectionBehavior {
    hideInFullscreen ? [.canJoinAllSpaces] : [.canJoinAllSpaces, .fullScreenAuxiliary]
  }

  /// Handles a file drag released anywhere on the panel that no SwiftUI drop
  /// target claimed — the whole-panel drop fallback. Returns acceptance.
  var panelFileDropHandler: (([URL]) -> Bool)?
  /// Mirrors the panel-level drag state so the dock can highlight even when the
  /// drag never reaches a SwiftUI drop target.
  var externalFileDropTargetingChanged: ((Bool) -> Void)?
  /// Sent when the drag session is over, including the sessions
  /// `draggingExited(_:)` never reports — an Escape cancel, or a drop target
  /// rebuilt mid-drag — so SwiftUI can clear targeting state it would otherwise
  /// latch until the next drag enters and exits.
  var fileDragSessionEnded: (() -> Void)?
  private var pendingDropURLs: [URL] = []
  private let dropLog = Logger(subsystem: "com.freedock.app", category: "drops")

  private let edgeTolerance: CGFloat = 2

  private var reduceMotion: Bool {
    NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  }

  override var canBecomeKey: Bool { quickLaunchKeyModeEnabled }
  override var canBecomeMain: Bool { false }

  override func performClose(_ sender: Any?) {
    if quickLaunchKeyModeEnabled { onQuickLaunchClose?() } else { super.performClose(sender) }
  }

  override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
    if menuItem.action == #selector(NSWindow.performClose(_:)), quickLaunchKeyModeEnabled {
      return true
    }
    return super.validateMenuItem(menuItem)
  }

  /// The frame users expect to restore to, even while an edge-docked panel is hidden.
  var frameForPersistence: NSRect {
    shownFrame ?? frame
  }

  var dockedEdgeForLayout: DockScreenEdge? {
    resizeAnchorEdge(for: frameForPersistence)
  }

  private func enforcedSize(for intrinsicSize: NSSize) -> NSSize {
    if dockOrientation == .vertical {
      return NSSize(
        width: max(intrinsicSize.width, 58),
        height: max(intrinsicSize.height, 86)
      )
    }
    return NSSize(
      width: max(intrinsicSize.width, 86),
      height: max(intrinsicSize.height, 58)
    )
  }

  init(dockID: UUID, contentRect: NSRect) {
    self.dockID = dockID
    super.init(
      contentRect: contentRect,
      styleMask: [.borderless, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    alphaValue = 1.0
    isFloatingPanel = true
    becomesKeyOnlyIfNeeded = true
    hidesOnDeactivate = false
    acceptsMouseMovedEvents = true
    level = .floating
    isOpaque = false
    backgroundColor = .clear
    // The shelf draws its own shape-aware shadow; a window shadow would outline
    // the transparent magnification headroom as a second, rectangular border.
    hasShadow = false
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    isMovableByWindowBackground = false
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isReleasedWhenClosed = false
    delegate = self
    // Whole-panel fallback for app drops; SwiftUI's own targets still get the
    // first claim on anything they understand.
    registerForDraggedTypes([.fileURL])

    let notificationCenter = NotificationCenter.default
    notificationCenter.addObserver(
      self,
      selector: #selector(menuDidBeginTracking(_:)),
      name: NSMenu.didBeginTrackingNotification,
      object: nil
    )
    notificationCenter.addObserver(
      self,
      selector: #selector(menuDidEndTracking(_:)),
      name: NSMenu.didEndTrackingNotification,
      object: nil
    )
    // Fullscreen is a property of the active space, not of this window, so the
    // panel has to be told when the space or the screen layout changes. Both
    // observers live as long as the panel; see `removeFullscreenObservers()`.
    spaceChangeObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.activeSpaceDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.updateFullscreenVisibility() }
    }
    screenParametersObserver = notificationCenter.addObserver(
      forName: NSApplication.didChangeScreenParametersNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.updateFullscreenVisibility() }
    }
  }

  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    isAutoHidden ? frameRect : super.constrainFrameRect(frameRect, to: screen)
  }

  func windowWillMove(_: Notification) {
    guard !isAutoHidden, resizeInteractionTokens.isEmpty else { return }
    isUserMovingWindow = true
    hideWorkItem?.cancel()
  }

  func windowDidMove(_: Notification) {
    guard isUserMovingWindow, resizeInteractionTokens.isEmpty else { return }
    moveCompletionWorkItem?.cancel()

    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.isUserMovingWindow = false
      self.dockDelegate?.dockPanelDidMove(self)
    }
    moveCompletionWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
  }

  func windowDidResignKey(_: Notification) {
    dockDelegate?.dockPanelDidResignKey(self)
  }

  func setQuickLaunchKeyMode(_ enabled: Bool) {
    quickLaunchKeyModeEnabled = enabled
  }

  func setPositionLocked(_ locked: Bool) {
    // Moving is owned exclusively by DockDragHandleView so AppKit never
    // mistakes an icon reorder gesture for a background-window drag.
    if isPositionLocked != locked { isPositionLocked = locked }
    isMovableByWindowBackground = false
  }

  func setContentView<V: View>(_ view: V) {
    let container = DockContainerView(
      frame: NSRect(origin: .zero, size: NSSize(width: 400, height: 70)))
    container.dockPanel = self

    let hosting = DockHostingView(rootView: view)
    hosting.frame = container.bounds
    hosting.autoresizingMask = [.width, .height]
    hosting.wantsLayer = true
    // Corner treatment belongs to the shelf itself, not the larger transparent
    // hosting view that also reserves room for icon magnification.
    hosting.layer?.cornerRadius = 0
    container.addSubview(hosting)
    hostingView = hosting
    contentView = container
    let intrinsicSize = hosting.intrinsicContentSize
    let enforcedSize = enforcedSize(for: intrinsicSize)
    container.setFrameSize(enforcedSize)
    hosting.frame = container.bounds
    setContentSize(enforcedSize)
  }

  func resizeToFitContent() {
    guard let container = contentView,
      let hosting = hostingView
    else { return }

    let isInteractiveResize = !resizeInteractionTokens.isEmpty
    let wasAutoHidden = isAutoHidden
    let hiddenEdge = autoHideEdge
    let hiddenVisibleFrame = activeScreen?.visibleFrame
    let originalFrame =
      isInteractiveResize
      ? (resizeReferenceFrame ?? frame)
      : frameForPersistence
    let preservedEdge =
      isInteractiveResize
      ? resizeReferenceEdge
      : resizeAnchorEdge(for: originalFrame)
    hosting.invalidateIntrinsicContentSize()
    hosting.layoutSubtreeIfNeeded()
    let intrinsicSize = hosting.fittingSize
    let enforcedSize = enforcedSize(for: intrinsicSize)
    let anchoredFrame = DockPanelResizeGeometry.anchoredFrame(
      from: originalFrame,
      size: enforcedSize,
      orientation: dockOrientation,
      dockedEdge: preservedEdge
    )

    container.setFrameSize(enforcedSize)
    hosting.frame = container.bounds
    if wasAutoHidden,
      let hiddenEdge,
      let hiddenVisibleFrame
    {
      shownFrame = anchoredFrame
      setFrame(
        DockDisplayGeometry.hiddenFrame(
          anchoredFrame,
          at: hiddenEdge,
          in: hiddenVisibleFrame
        ),
        display: true
      )
    } else {
      // Growing the dock near an edge must not push it past that edge.
      let target =
        activeScreen.map {
          DockDisplayGeometry.clamped(anchoredFrame, to: $0.visibleFrame)
        } ?? anchoredFrame
      setFrame(target, display: true)
      if shownFrame != nil {
        shownFrame = target
      }
    }
  }

  // MARK: - Whole-panel drop fallback

  /// AppKit calls these when no SwiftUI drop target inside the panel claimed the
  /// drag, which is what makes "drop the app anywhere on the dock" true.
  func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    pendingDropURLs = fileURLs(in: sender.draggingPasteboard)
    guard canAcceptPendingDrop else {
      dropLog.notice(
        "panel drop refused \(self.pendingDropURLs.count, privacy: .public) url(s)"
      )
      return []
    }
    dropLog.notice(
      "panel drop entered \(self.pendingDropURLs.count, privacy: .public) file(s)"
    )
    externalFileDropTargetingChanged?(true)
    return .copy
  }

  func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    canAcceptPendingDrop ? .copy : []
  }

  func draggingExited(_ sender: NSDraggingInfo?) {
    finishFileDragTargeting()
  }

  /// AppKit always ends the drag session, even when `draggingExited(_:)` is
  /// skipped because the drag was cancelled or the target was rebuilt, so this
  /// is the reset the dock can actually rely on. `NSDraggingDestination`'s
  /// method is optional, which is why it is not an `override`.
  func draggingEnded(_ sender: NSDraggingInfo) {
    dropLog.notice("panel drag session ended")
    finishFileDragTargeting()
  }

  /// Drops everything latched for the drag that just ended. Both exit paths
  /// share it, and calling it twice is harmless.
  func finishFileDragTargeting() {
    pendingDropURLs = []
    externalFileDropTargetingChanged?(false)
    fileDragSessionEnded?()
  }

  func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
    canAcceptPendingDrop
  }

  func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    let urls = pendingDropURLs
    pendingDropURLs = []
    externalFileDropTargetingChanged?(false)
    guard let panelFileDropHandler, !urls.isEmpty else { return false }
    let accepted = panelFileDropHandler(urls)
    dropLog.notice("panel drop performed accepted=\(accepted, privacy: .public)")
    return accepted
  }

  /// Anything SwiftUI does not claim still lands here: app icons keep their
  /// open-with and pinning meanings, folders their transfer meaning, trash its
  /// own — everything else appends to the dock.
  private var canAcceptPendingDrop: Bool {
    panelFileDropHandler != nil && !pendingDropURLs.isEmpty
  }

  private func fileURLs(in pasteboard: NSPasteboard) -> [URL] {
    pasteboard.readObjects(
      forClasses: [NSURL.self],
      options: [.urlReadingFileURLsOnly: true]
    ) as? [URL] ?? []
  }

  /// Prevent docks from landing off-screen (e.g., after monitor disconnect or a
  /// drag past the screen edge). Hidden docks keep their hidden edge, but the
  /// frame they reveal to is clamped too, so they stay reachable.
  func clampToVisibleFrame(on preferredScreen: NSScreen? = nil) {
    guard let screen = preferredScreen ?? activeScreen ?? NSScreen.screens.first else {
      return
    }
    let vf = screen.visibleFrame

    if isAutoHidden, let restingFrame = shownFrame, let edge = autoHideEdge {
      let clampedResting = DockDisplayGeometry.clamped(restingFrame, to: vf)
      shownFrame = clampedResting
      setFrame(
        DockDisplayGeometry.hiddenFrame(clampedResting, at: edge, in: vf),
        display: true
      )
      return
    }

    setFrame(DockDisplayGeometry.clamped(frame, to: vf), display: true)
    updateAutoHideEdge()
  }

  /// Enables slide-away auto-hide only when this dock rests on a screen edge.
  ///
  /// `restingFrame` is for a caller that has just begun a snap animation: in
  /// that run-loop turn `frame` is still the frame the panel is animating away
  /// from, so a dock dropped slightly off an edge would measure its edge
  /// distance against the wrong frame and lose auto-hide entirely. Callers
  /// that are not animating pass `nil` and keep the live frame.
  func updateAutoHideEdge(restingFrame: NSRect? = nil) {
    guard autoHideWhenDocked,
      !isAutoHidden,
      let visibleFrame = activeScreen?.visibleFrame
    else { return }

    let currentFrame = restingFrame ?? frame
    shownFrame = currentFrame

    let candidates: [(DockScreenEdge, CGFloat)] = [
      (.left, abs(currentFrame.minX - visibleFrame.minX)),
      (.right, abs(currentFrame.maxX - visibleFrame.maxX)),
      (.bottom, abs(currentFrame.minY - visibleFrame.minY)),
      (.top, abs(currentFrame.maxY - visibleFrame.maxY)),
    ].filter { allowedAutoHideEdges.contains($0.0) }

    autoHideEdge = candidates.min { $0.1 < $1.1 }.flatMap {
      $0.1 <= edgeTolerance ? $0.0 : nil
    }
  }

  func scheduleAutoHide() {
    hideWorkItem?.cancel()

    guard autoHideWhenDocked,
      !isFullscreenHidden,
      transientInteractionTokens.isEmpty,
      let edge = autoHideEdge,
      let visibleFrame = activeScreen?.visibleFrame,
      let restingFrame = shownFrame
    else { return }

    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      guard !self.isAutoHidden, !self.isFullscreenHidden else { return }

      self.revealCompletionWorkItem?.cancel()
      self.revealCompletionWorkItem = nil
      self.isAutoHideRevealInProgress = false
      self.isAutoHidden = true
      self.ignoresMouseEvents = true
      self.dockContainer?.showRevealIndicator(at: self.revealEdge(for: edge))
      self.hostingView?.alphaValue = 0
      self.hostingView?.isHidden = true
      let hiddenFrame = DockDisplayGeometry.hiddenFrame(
        restingFrame,
        at: edge,
        in: visibleFrame
      )
      if DockMotionPolicy.shouldAnimate(
        reduceMotion: self.reduceMotion
      ) {
        NSAnimationContext.runAnimationGroup { context in
          context.duration = DockMotionPolicy.duration(
            0.24,
            reduceMotion: self.reduceMotion
          )
          context.timingFunction = CAMediaTimingFunction(
            name: .easeInEaseOut
          )
          self.animator().setFrame(hiddenFrame, display: true)
        }
      } else {
        self.setFrame(hiddenFrame, display: true)
      }
    }

    hideWorkItem = work
    DispatchQueue.main.asyncAfter(
      deadline: .now() + max(0.1, autoHideDelay),
      execute: work
    )
  }

  func cancelAutoHide() {
    hideWorkItem?.cancel()
    guard isAutoHidden, let restingFrame = shownFrame else { return }

    isAutoHidden = false
    ignoresMouseEvents = false
    delayedReveal?.cancel()
    delayedReveal = nil
    isAutoHideRevealInProgress = true
    revealCompletionWorkItem?.cancel()
    hostingView?.isHidden = false
    if reduceMotion {
      hostingView?.alphaValue = 1
      setFrame(restingFrame, display: true)
      isAutoHideRevealInProgress = false
      dockContainer?.hideRevealIndicator()
      return
    }

    hostingView?.alphaValue = 0
    NSAnimationContext.runAnimationGroup { context in
      context.duration = DockMotionPolicy.duration(
        0.28,
        reduceMotion: self.reduceMotion
      )
      context.timingFunction = CAMediaTimingFunction(name: .easeOut)
      self.hostingView?.animator().alphaValue = 1
      self.animator().setFrame(restingFrame, display: true)
    }

    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.isAutoHideRevealInProgress = false
      self.revealCompletionWorkItem = nil
      self.dockContainer?.hideRevealIndicator()
    }
    revealCompletionWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
  }

  func revealImmediately() {
    hideWorkItem?.cancel()
    ignoresMouseEvents = false
    delayedReveal?.cancel()
    delayedReveal = nil
    guard isAutoHidden || isAutoHideRevealInProgress,
      let restingFrame = shownFrame
    else { return }

    revealCompletionWorkItem?.cancel()
    revealCompletionWorkItem = nil
    isAutoHideRevealInProgress = false
    isAutoHidden = false
    hostingView?.isHidden = false
    hostingView?.alphaValue = 1
    dockContainer?.hideRevealIndicator()
    setFrame(restingFrame, display: true)
  }

  // MARK: - Fullscreen spaces

  /// Re-evaluates whether a fullscreen space owns the panel's screen and orders
  /// the panel out or back in accordingly. Safe to call at any time, and safe to
  /// call repeatedly: only the visible state changes.
  func updateFullscreenVisibility() {
    guard !isTornDown else { return }
    if shouldHideForFullscreenSpace {
      hideForFullscreenSpace()
    } else {
      restoreAfterFullscreenSpace()
    }
  }

  /// The show path's entry point: order the panel front the way an ordinary
  /// space expects, then let the policy take it straight back out if a
  /// fullscreen space already owns this screen. Both orders land in the same
  /// run-loop turn, so a dock that must hide never paints over the fullscreen app.
  func showRespectingFullscreenPolicy() {
    guard !isTornDown else { return }
    orderFrontRegardless()
    updateFullscreenVisibility()
    if isFullscreenHidden {
      // The show path asked for the dock; a fullscreen space only defers it.
      wasVisibleBeforeFullscreenHide = true
    }
  }

  /// Uses the panel's own screen rather than `NSScreen.main`, which follows
  /// keyboard focus across displays and would make a dock parked on another
  /// display flicker whenever focus moved.
  private var shouldHideForFullscreenSpace: Bool {
    guard hideInFullscreen, let screen = activeScreen else { return false }
    return DockFullscreenPolicy.shouldHide(
      hideInFullscreen: hideInFullscreen,
      frontmostWindowCoversScreen: frontmostWindowCovers(screen)
    )
  }

  private func hideForFullscreenSpace() {
    guard !isFullscreenHidden else { return }
    isFullscreenHidden = true
    // Only ever step aside on behalf of a panel that was on screen, so the dock
    // does not appear later for a space the user never had it on.
    wasVisibleBeforeFullscreenHide = wasVisibleBeforeFullscreenHide || isVisible
    // The auto-hide timers mean nothing while the panel is out, and a panel that
    // was slid away has to return to its resting frame before it can come back.
    cancelAutoHide()
    hideWorkItem?.cancel()
    delayedReveal?.cancel()
    delayedReveal = nil
    orderOut(nil)
  }

  private func restoreAfterFullscreenSpace() {
    guard isFullscreenHidden else { return }
    isFullscreenHidden = false
    let wasVisible = wasVisibleBeforeFullscreenHide
    wasVisibleBeforeFullscreenHide = false
    guard wasVisible else { return }

    // Nothing about the panel changed while it was out, so reassert the state it
    // had instead of trusting whatever AppKit did to a window it considers off
    // screen: same level, same collection behaviour, then back to the front.
    level = .floating
    collectionBehavior = visibleCollectionBehavior
    orderFrontRegardless()
    if autoHideWhenDocked {
      scheduleAutoHide()
    }
  }

  /// Whether the frontmost application's first on-screen, layer-0 window spans
  /// the given screen. Window-server frames are top-left based, so they are
  /// flipped into Cocoa coordinates before the comparison.
  private func frontmostWindowCovers(_ screen: NSScreen) -> Bool {
    guard let windowFrame = frontmostWindowFrame() else { return false }
    return DockFullscreenPolicy.coversScreen(windowFrame, screenFrame: screen.frame)
  }

  private func frontmostWindowFrame() -> CGRect? {
    guard
      let processIdentifier = NSWorkspace.shared.frontmostApplication?.processIdentifier,
      let rawWindows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements],
        kCGNullWindowID
      ) as? [[String: Any]]
    else { return nil }

    let primaryScreenHeight = DockDisplayManager.primaryScreen?.frame.height ?? 0
    // The window server lists windows front to back, so the first layer-0 window
    // of the frontmost application is the one the user is looking at.
    for values in rawWindows {
      guard
        (values[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == processIdentifier,
        (values[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
        (values[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0.01,
        let bounds = values[kCGWindowBounds as String] as? NSDictionary
      else { continue }
      var frame = CGRect.zero
      guard CGRectMakeWithDictionaryRepresentation(bounds, &frame) else { continue }
      return DockFullscreenPolicy.cocoaFrame(
        fromWindowServerFrame: frame,
        primaryScreenHeight: primaryScreenHeight
      )
    }
    return nil
  }

  private func removeFullscreenObservers() {
    if let spaceChangeObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(spaceChangeObserver)
      self.spaceChangeObserver = nil
    }
    if let screenParametersObserver {
      NotificationCenter.default.removeObserver(screenParametersObserver)
      self.screenParametersObserver = nil
    }
  }

  /// Hooks the mouse-move events that watch for a hover on the hidden edge.
  /// Idempotent: monitors already installed are left alone.
  private func installEdgeTracking() {
    if edgeMouseMonitor == nil {
      edgeMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
        .mouseMoved, .leftMouseDragged,
      ]) { [weak self] _ in
        MainActor.assumeIsolated { self?.trackHiddenEdge() }
      }
    }
    if localEdgeMouseMonitor == nil {
      localEdgeMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [
        .mouseMoved, .leftMouseDragged,
      ]) { [weak self] event in
        self?.trackHiddenEdge()
        return event
      }
    }
  }

  /// Unhooks the edge monitors. Safe to call when none are installed, and safe
  /// to call twice.
  private func removeEdgeTracking() {
    if let edgeMouseMonitor {
      NSEvent.removeMonitor(edgeMouseMonitor)
      self.edgeMouseMonitor = nil
    }
    if let localEdgeMouseMonitor {
      NSEvent.removeMonitor(localEdgeMouseMonitor)
      self.localEdgeMouseMonitor = nil
    }
  }

  private func trackHiddenEdge() {
    guard isAutoHidden, let edge = autoHideEdge, let visible = activeScreen?.visibleFrame,
      let resting = shownFrame
    else { return }
    let point = NSEvent.mouseLocation
    let alongShelf =
      dockOrientation == .horizontal
      ? (resting.minX...resting.maxX).contains(point.x)
      : (resting.minY...resting.maxY).contains(point.y)
    let atEdge: Bool
    switch edge {
    case .left: atEdge = abs(point.x - visible.minX) <= 2
    case .right: atEdge = abs(point.x - visible.maxX) <= 2
    case .top: atEdge = abs(point.y - visible.maxY) <= 2
    case .bottom: atEdge = abs(point.y - visible.minY) <= 2
    }
    guard alongShelf && atEdge else {
      delayedReveal?.cancel()
      delayedReveal = nil
      return
    }
    guard delayedReveal == nil else { return }
    let work = DispatchWorkItem { [weak self] in self?.cancelAutoHide() }
    delayedReveal = work
    DispatchQueue.main.asyncAfter(deadline: .now() + max(0, revealDelay), execute: work)
  }

  /// Keeps the dock visible while a child interaction, such as a folder stack,
  /// is open. Tokens allow independent interactions to overlap safely.
  func beginTransientInteraction() -> UUID {
    let token = UUID()
    transientInteractionTokens.insert(token)
    revealImmediately()
    hideWorkItem?.cancel()
    return token
  }

  func endTransientInteraction(_ token: UUID) {
    guard transientInteractionTokens.remove(token) != nil,
      transientInteractionTokens.isEmpty
    else {
      return
    }
    updateAutoHideEdge()
    if !pointerIsOverDock {
      scheduleAutoHide()
    }
  }

  @objc private func menuDidBeginTracking(_ notification: Notification) {
    guard let menu = notification.object as? NSMenu else { return }
    let menuID = ObjectIdentifier(menu)
    guard menuInteractionTokens[menuID] == nil else { return }

    let menuAlreadyBelongsToDock = !menuInteractionTokens.isEmpty
    guard menuAlreadyBelongsToDock || pointerIsOverDock else { return }

    dockDelegate?.dockPanelMenuDidBeginTracking(self)
    menuInteractionTokens[menuID] = beginTransientInteraction()
  }

  @objc private func menuDidEndTracking(_ notification: Notification) {
    guard let menu = notification.object as? NSMenu,
      let token = menuInteractionTokens.removeValue(
        forKey: ObjectIdentifier(menu)
      )
    else {
      return
    }
    endTransientInteraction(token)
  }

  /// Holds the panel steady for the duration of an interactive resize.
  ///
  /// The token makes cleanup safe when AppKit interrupts a drag because the
  /// view is removed, the mouse-up arrives elsewhere, or the panel closes.
  func beginResizeInteraction() -> UUID {
    let token = UUID()
    let isFirstResizeInteraction = resizeInteractionTokens.isEmpty
    resizeInteractionTokens.insert(token)
    transientInteractionTokens.insert(token)

    guard isFirstResizeInteraction else { return token }

    isUserResizing = true

    moveCompletionWorkItem?.cancel()
    moveCompletionWorkItem = nil
    isUserMovingWindow = false
    hideWorkItem?.cancel()
    revealImmediately()
    isMovableByWindowBackground = false
    resizeReferenceFrame = frame
    resizeReferenceEdge = resizeAnchorEdge(for: frame)
    return token
  }

  func endResizeInteraction(_ token: UUID) {
    guard resizeInteractionTokens.remove(token) != nil else { return }
    transientInteractionTokens.remove(token)
    guard resizeInteractionTokens.isEmpty else { return }

    isUserResizing = false

    resizeReferenceFrame = nil
    resizeReferenceEdge = nil
    if let dockDelegate {
      setPositionLocked(dockDelegate.lockPositions)
    }
    updateAutoHideEdge()
    if transientInteractionTokens.isEmpty {
      scheduleAutoHide()
    }
  }

  func tearDown() {
    isTornDown = true
    delayedReveal?.cancel()
    removeEdgeTracking()
    removeFullscreenObservers()
    hideWorkItem?.cancel()
    revealCompletionWorkItem?.cancel()
    moveCompletionWorkItem?.cancel()
    NotificationCenter.default.removeObserver(
      self,
      name: NSMenu.didBeginTrackingNotification,
      object: nil
    )
    NotificationCenter.default.removeObserver(
      self,
      name: NSMenu.didEndTrackingNotification,
      object: nil
    )
    menuInteractionTokens.removeAll()
    transientInteractionTokens.removeAll()
    resizeInteractionTokens.removeAll()
    resizeReferenceFrame = nil
    resizeReferenceEdge = nil
    quickLaunchKeyModeEnabled = false
    isUserResizing = false
    isUserMovingWindow = false
    isAutoHidden = false
    isAutoHideRevealInProgress = false
    isFullscreenHidden = false
    wasVisibleBeforeFullscreenHide = false
    dockContainer?.hideRevealIndicator()
    hostingView?.isHidden = false
    hostingView?.alphaValue = 1
    dockDelegate = nil
    onQuickLaunchClose = nil
    // These capture the SwiftUI view, which owns this panel; nil them or they leak.
    externalFileDropTargetingChanged = nil
    fileDragSessionEnded = nil
    panelFileDropHandler = nil
    delegate = nil
    orderOut(nil)
    contentView = nil
    close()
  }

  deinit {
    // Belt and braces: a panel dropped without `tearDown()` must not leave its
    // event taps alive, because they hold nothing of ours but still fire on
    // every mouse move.
    if let edgeMouseMonitor { NSEvent.removeMonitor(edgeMouseMonitor) }
    if let localEdgeMouseMonitor { NSEvent.removeMonitor(localEdgeMouseMonitor) }
    // The notification blocks capture only `self` weakly, but a live observer
    // would still wake a dead panel, so they go here for the same reason.
    if let spaceChangeObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(spaceChangeObserver)
    }
    if let screenParametersObserver {
      NotificationCenter.default.removeObserver(screenParametersObserver)
    }
  }

  private var dockContainer: DockContainerView? {
    contentView as? DockContainerView
  }

  private var pointerIsOverDock: Bool {
    dockContainer?.isPointerInside == true
      || frame.contains(NSEvent.mouseLocation)
  }

  private func revealEdge(for edge: DockScreenEdge) -> DockRevealEdge {
    switch edge {
    case .left: return .left
    case .right: return .right
    case .top: return .top
    case .bottom: return .bottom
    }
  }

  private var activeScreen: NSScreen? {
    let center = NSPoint(x: frame.midX, y: frame.midY)
    return NSScreen.screens.first(where: { $0.frame.contains(center) })
      ?? screen
      ?? NSScreen.main
  }

  private func resizeAnchorEdge(for frame: NSRect) -> DockScreenEdge? {
    if let autoHideEdge {
      return autoHideEdge
    }
    guard let visibleFrame = activeScreen?.visibleFrame else { return nil }
    return DockPanelResizeGeometry.dockedEdge(
      of: frame,
      in: visibleFrame,
      orientation: dockOrientation,
      tolerance: edgeTolerance
    )
  }

}
