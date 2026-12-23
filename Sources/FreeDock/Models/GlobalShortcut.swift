import AppKit
import Carbon.HIToolbox
import Foundation

enum GlobalShortcutAction: String, Codable, CaseIterable, Sendable {
  case showHideDocks
  case quickLaunch

  var title: String {
    switch self {
    case .showHideDocks:
      return "Show or hide docks"
    case .quickLaunch:
      return "Quick Launch"
    }
  }
}

enum ShortcutRegistrationID {
  static let showHide: UInt32 = 1
  static let quickLaunch: UInt32 = 100

  static func profile(_ index: Int) -> UInt32 {
    UInt32(index + 1_000)
  }
}

struct GlobalShortcut: Codable, Equatable, Hashable, Sendable {
  static let supportedModifierMask =
    UInt32(cmdKey) | UInt32(optionKey) | UInt32(controlKey) | UInt32(shiftKey)

  static let defaultShowHide = GlobalShortcut(
    keyCode: UInt32(kVK_Space),
    modifiers: UInt32(controlKey) | UInt32(optionKey)
  )
  static let defaultQuickLaunch = GlobalShortcut(
    keyCode: UInt32(kVK_Space),
    modifiers: UInt32(cmdKey) | UInt32(shiftKey)
  )

  var keyCode: UInt32
  var modifiers: UInt32

  init(keyCode: UInt32, modifiers: UInt32) {
    self.keyCode = keyCode
    self.modifiers = modifiers & Self.supportedModifierMask
  }

  var isValid: Bool {
    modifiers != 0 && Self.keyName(for: keyCode) != nil
  }

  var displayName: String {
    var result = ""
    if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
    if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
    if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
    if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
    result += Self.keyName(for: keyCode) ?? "Key \(keyCode)"
    return result
  }

  static func keyName(for keyCode: UInt32) -> String? {
    keyNames[keyCode]
  }

  /// The menu key equivalent for this shortcut's Carbon key code.
  var menuKeyEquivalent: String? {
    guard let keyName = Self.keyName(for: keyCode) else { return nil }
    return Self.menuKeyEquivalent(for: keyName)
  }

  /// The AppKit modifier mask matching this shortcut's Carbon modifiers.
  var menuModifierFlags: NSEvent.ModifierFlags {
    var flags: NSEvent.ModifierFlags = []
    if modifiers & UInt32(cmdKey) != 0 {
      flags.insert(.command)
    }
    if modifiers & UInt32(optionKey) != 0 {
      flags.insert(.option)
    }
    if modifiers & UInt32(controlKey) != 0 {
      flags.insert(.control)
    }
    if modifiers & UInt32(shiftKey) != 0 {
      flags.insert(.shift)
    }
    return flags
  }

  /// Applies this shortcut to a menu item's key equivalent and modifiers.
  func configureMenuShortcut(_ item: NSMenuItem) {
    guard let keyEquivalent = menuKeyEquivalent else { return }
    item.keyEquivalent = keyEquivalent
    item.keyEquivalentModifierMask = menuModifierFlags
  }

  /// The menu key equivalent for a Carbon key name (`keyName(for:)`).
  static func menuKeyEquivalent(for keyName: String) -> String? {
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

    guard let value = specialKeyEquivalents[keyName],
      let scalar = UnicodeScalar(value)
    else { return nil }
    return String(Character(scalar))
  }

  private static let specialKeyEquivalents: [String: UInt32] = [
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

  private static let keyNames: [UInt32: String] = [
    UInt32(kVK_Space): "Space",
    UInt32(kVK_Return): "Return",
    UInt32(kVK_Tab): "Tab",
    UInt32(kVK_Delete): "Delete",
    UInt32(kVK_ForwardDelete): "Forward Delete",
    UInt32(kVK_Escape): "Escape",
    UInt32(kVK_LeftArrow): "←",
    UInt32(kVK_RightArrow): "→",
    UInt32(kVK_UpArrow): "↑",
    UInt32(kVK_DownArrow): "↓",
    UInt32(kVK_Home): "Home",
    UInt32(kVK_End): "End",
    UInt32(kVK_PageUp): "Page Up",
    UInt32(kVK_PageDown): "Page Down",
    UInt32(kVK_F1): "F1", UInt32(kVK_F2): "F2",
    UInt32(kVK_F3): "F3", UInt32(kVK_F4): "F4",
    UInt32(kVK_F5): "F5", UInt32(kVK_F6): "F6",
    UInt32(kVK_F7): "F7", UInt32(kVK_F8): "F8",
    UInt32(kVK_F9): "F9", UInt32(kVK_F10): "F10",
    UInt32(kVK_F11): "F11", UInt32(kVK_F12): "F12",
    UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B",
    UInt32(kVK_ANSI_C): "C", UInt32(kVK_ANSI_D): "D",
    UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
    UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H",
    UInt32(kVK_ANSI_I): "I", UInt32(kVK_ANSI_J): "J",
    UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
    UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N",
    UInt32(kVK_ANSI_O): "O", UInt32(kVK_ANSI_P): "P",
    UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
    UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T",
    UInt32(kVK_ANSI_U): "U", UInt32(kVK_ANSI_V): "V",
    UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
    UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
    UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1",
    UInt32(kVK_ANSI_2): "2", UInt32(kVK_ANSI_3): "3",
    UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
    UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7",
    UInt32(kVK_ANSI_8): "8", UInt32(kVK_ANSI_9): "9",
    UInt32(kVK_ANSI_Minus): "-", UInt32(kVK_ANSI_Equal): "=",
    UInt32(kVK_ANSI_LeftBracket): "[",
    UInt32(kVK_ANSI_RightBracket): "]",
    UInt32(kVK_ANSI_Backslash): "\\",
    UInt32(kVK_ANSI_Semicolon): ";",
    UInt32(kVK_ANSI_Quote): "'",
    UInt32(kVK_ANSI_Comma): ",", UInt32(kVK_ANSI_Period): ".",
    UInt32(kVK_ANSI_Slash): "/", UInt32(kVK_ANSI_Grave): "`",
  ]
}

struct ProfileShortcutAssignment: Codable, Equatable, Sendable, Identifiable {
  var profileID: UUID
  var shortcut: GlobalShortcut?

  var id: UUID { profileID }
}

struct GlobalShortcutSettings: Codable, Equatable, Sendable {
  var showHideDocks: GlobalShortcut
  var quickLaunch: GlobalShortcut
  private(set) var profileShortcuts: [ProfileShortcutAssignment]

  init(
    showHideDocks: GlobalShortcut = .defaultShowHide,
    quickLaunch: GlobalShortcut = .defaultQuickLaunch,
    profileShortcuts: [ProfileShortcutAssignment] = []
  ) {
    self.showHideDocks = showHideDocks
    self.quickLaunch = quickLaunch
    self.profileShortcuts = profileShortcuts
  }

  private enum CodingKeys: String, CodingKey {
    case showHideDocks
    case quickLaunch
    case profileShortcuts
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // One missing or mistyped shortcut costs that shortcut, not the whole block:
    // a damaged show/hide binding must not take the Quick Launch one — or the
    // per-profile assignments, which live under their own key — down with it.
    showHideDocks =
      (try? container.decodeIfPresent(
        GlobalShortcut.self,
        forKey: .showHideDocks
      )) ?? GlobalShortcut.defaultShowHide
    quickLaunch =
      (try? container.decodeIfPresent(
        GlobalShortcut.self,
        forKey: .quickLaunch
      )) ?? GlobalShortcut.defaultQuickLaunch
    profileShortcuts = container.tolerantArray(
      ProfileShortcutAssignment.self,
      forKey: .profileShortcuts
    )
  }

  func shortcut(for action: GlobalShortcutAction) -> GlobalShortcut {
    self[keyPath: Self.keyPath(for: action)]
  }

  mutating func set(_ shortcut: GlobalShortcut, for action: GlobalShortcutAction) {
    self[keyPath: Self.keyPath(for: action)] = shortcut
  }

  /// Single key-path mapping driving both accessors, so a new action cannot be
  /// wired into one and forgotten in the other.
  private static func keyPath(
    for action: GlobalShortcutAction
  ) -> WritableKeyPath<GlobalShortcutSettings, GlobalShortcut> {
    switch action {
    case .showHideDocks: \.showHideDocks
    case .quickLaunch: \.quickLaunch
    }
  }

  func shortcut(forProfile profileID: UUID) -> GlobalShortcut? {
    profileShortcuts.first(where: { $0.profileID == profileID })?.shortcut
  }

  mutating func setProfileShortcut(
    _ shortcut: GlobalShortcut?,
    for profileID: UUID
  ) {
    if let index = profileShortcuts.firstIndex(where: {
      $0.profileID == profileID
    }) {
      profileShortcuts[index].shortcut = shortcut
    } else {
      profileShortcuts.append(
        ProfileShortcutAssignment(
          profileID: profileID,
          shortcut: shortcut
        ))
    }
  }

  mutating func reconcileProfiles(_ profiles: [DockProfile]) {
    let profileIDs = Set(profiles.map(\.id))
    var retained: [ProfileShortcutAssignment] = []
    var seenIDs: Set<UUID> = []
    for assignment in profileShortcuts
    where
      profileIDs.contains(assignment.profileID)
      && seenIDs.insert(assignment.profileID).inserted
    {
      retained.append(assignment)
    }

    var used = Set(retained.compactMap(\.shortcut))
    used.insert(showHideDocks)
    used.insert(quickLaunch)
    for profile in profiles where !seenIDs.contains(profile.id) {
      let shortcut = Self.defaultProfileShortcuts.first(where: {
        !used.contains($0)
      })
      retained.append(
        ProfileShortcutAssignment(
          profileID: profile.id,
          shortcut: shortcut
        ))
      if let shortcut { used.insert(shortcut) }
    }
    profileShortcuts = retained
  }

  func validationError() -> String? {
    guard showHideDocks.isValid, quickLaunch.isValid else {
      return "Shortcuts need a supported key and at least one modifier."
    }
    guard showHideDocks != quickLaunch else {
      return "Show/Hide and Quick Launch cannot use the same shortcut."
    }

    var used: Set<GlobalShortcut> = [showHideDocks, quickLaunch]
    for assignment in profileShortcuts {
      guard let shortcut = assignment.shortcut else { continue }
      guard shortcut.isValid else {
        return "Shortcuts need a supported key and at least one modifier."
      }
      guard used.insert(shortcut).inserted else {
        return "Each action and profile needs a unique shortcut."
      }
    }
    return nil
  }

  static let defaultProfileShortcuts: [GlobalShortcut] =
    GlobalShortcutManager.profileKeyCodes.map {
      GlobalShortcut(
        keyCode: $0,
        modifiers: GlobalShortcutManager.standardModifiers
      )
    }
}
