import Carbon.HIToolbox
import Foundation

struct ShortcutBinding: Equatable, Sendable {
  let keyCode: UInt32
  let modifiers: UInt32
}

final class GlobalShortcutManager: @unchecked Sendable {
  static let standardModifiers = UInt32(controlKey) | UInt32(optionKey)
  static let showHideKeyCode = UInt32(kVK_Space)
  static let quickLaunchModifiers = UInt32(cmdKey) | UInt32(shiftKey)
  static let quickLaunchKeyCode = UInt32(kVK_Space)
  static let profileKeyCodes: [UInt32] = [
    UInt32(kVK_ANSI_1),
    UInt32(kVK_ANSI_2),
    UInt32(kVK_ANSI_3),
    UInt32(kVK_ANSI_4),
    UInt32(kVK_ANSI_5),
    UInt32(kVK_ANSI_6),
    UInt32(kVK_ANSI_7),
    UInt32(kVK_ANSI_8),
    UInt32(kVK_ANSI_9),
  ]

  private static let signature: OSType = 0x4644_4F43  // "FDOC"
  private var eventHandler: EventHandlerRef?
  private var hotKeyReferences: [EventHotKeyRef] = []
  private var actions: [UInt32: @MainActor () -> Void] = [:]
  private var bindings: [UInt32: ShortcutBinding] = [:]
  private var recordingObservers: [NSObjectProtocol] = []
  private var isSuspended = false

  /// Identifiers whose most recent registration attempt was refused (for
  /// example a chord already owned by macOS or another app). The value always
  /// describes the current state of the live hot key table, not history: a
  /// successful retry removes its id. Callers use it to decide whether a
  /// shortcut set is genuinely installed before caching it as registered.
  private(set) var failedShortcutIDs: Set<UInt32> = []

  var hasRegistrationFailures: Bool { !failedShortcutIDs.isEmpty }

  static let recordingBegan = Notification.Name("FreeDockShortcutRecordingBegan")
  static let recordingEnded = Notification.Name("FreeDockShortcutRecordingEnded")

  @MainActor
  init() {
    installEventHandler()
    for (name, suspended) in [(Self.recordingBegan, true), (Self.recordingEnded, false)] {
      recordingObservers.append(
        NotificationCenter.default.addObserver(
          forName: name, object: nil, queue: .main
        ) { [weak self] _ in
          MainActor.assumeIsolated { self?.setSuspended(suspended) }
        })
    }
  }

  deinit {
    for observer in recordingObservers { NotificationCenter.default.removeObserver(observer) }
    for reference in hotKeyReferences { UnregisterEventHotKey(reference) }
    if let eventHandler { RemoveEventHandler(eventHandler) }
  }

  @MainActor
  private func setSuspended(_ suspended: Bool) {
    guard isSuspended != suspended else { return }
    isSuspended = suspended
    for reference in hotKeyReferences { UnregisterEventHotKey(reference) }
    hotKeyReferences.removeAll()
    guard !suspended else {
      // Everything is unregistered now, so no earlier failure is meaningful.
      failedShortcutIDs.removeAll()
      return
    }
    // Iterate a snapshot: `register` mutates `bindings` (and `hotKeyReferences`)
    // while we walk it, so reading the stored property directly would alias a
    // collection that is being modified during iteration.
    let pending = bindings
    var failed: Set<UInt32> = []
    for (id, binding) in pending {
      guard let action = actions[id] else { continue }
      let registered = register(
        id: id,
        keyCode: binding.keyCode,
        modifiers: binding.modifiers,
        action: action
      )
      if !registered { failed.insert(id) }
    }
    if !failed.isEmpty {
      let ids = failed.sorted().map(String.init).joined(separator: ", ")
      NSLog("FreeDock could not re-register global shortcuts after recording: ids \(ids)")
    }
  }

  @MainActor
  func reset() {
    for reference in hotKeyReferences {
      UnregisterEventHotKey(reference)
    }
    hotKeyReferences.removeAll()
    actions.removeAll()
    bindings.removeAll()
    failedShortcutIDs.removeAll()
  }

  @discardableResult
  @MainActor
  func register(
    id: UInt32,
    keyCode: UInt32,
    modifiers: UInt32 = GlobalShortcutManager.standardModifiers,
    action: @escaping @MainActor () -> Void
  ) -> Bool {
    guard eventHandler != nil else {
      failedShortcutIDs.insert(id)
      return false
    }
    bindings[id] = ShortcutBinding(keyCode: keyCode, modifiers: modifiers)
    actions[id] = action
    // While suspended nothing is registered; the binding is queued and the
    // resume path reports whatever macOS refuses to hand back.
    if isSuspended { return true }

    var reference: EventHotKeyRef?
    let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
    let status = RegisterEventHotKey(
      keyCode,
      modifiers,
      hotKeyID,
      GetApplicationEventTarget(),
      0,
      &reference
    )

    guard status == noErr, let reference else {
      failedShortcutIDs.insert(id)
      return false
    }
    failedShortcutIDs.remove(id)
    hotKeyReferences.append(reference)
    return true
  }

  @MainActor
  private func installEventHandler() {
    guard eventHandler == nil else { return }

    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )
    InstallEventHandler(
      GetApplicationEventTarget(),
      Self.handleEvent,
      1,
      &eventType,
      Unmanaged.passUnretained(self).toOpaque(),
      &eventHandler
    )
  }

  @MainActor
  private func performAction(for id: UInt32) {
    guard !isSuspended else { return }
    actions[id]?()
  }

  private static let handleEvent: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
      event,
      EventParamName(kEventParamDirectObject),
      EventParamType(typeEventHotKeyID),
      nil,
      MemoryLayout<EventHotKeyID>.size,
      nil,
      &hotKeyID
    )
    guard status == noErr, hotKeyID.signature == signature else {
      return OSStatus(eventNotHandledErr)
    }

    let manager = Unmanaged<GlobalShortcutManager>
      .fromOpaque(userData)
      .takeUnretainedValue()
    Task { @MainActor in
      manager.performAction(for: hotKeyID.id)
    }
    return noErr
  }
}
