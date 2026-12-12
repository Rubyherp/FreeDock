import Foundation

/// One settings pane. The window used to be two pages, each with its own
/// segmented tab bar, so reaching a control cost two chrome bars; panes are
/// peers here and the sidebar lists them directly.
enum PreferencesPane: String, CaseIterable, Identifiable, Hashable {
  case appearance = "Appearance"
  case layout = "Layout"
  case content = "Content"
  case behavior = "Behavior"
  case general = "General"
  case profiles = "Profiles"
  case privacy = "Privacy"
  case backups = "Backups"

  var id: String { rawValue }

  var title: String { rawValue }

  /// Sidebar grouping. Dock panes belong to the selected dock, so their heading
  /// is that dock's name; the app panes sit under one fixed heading.
  var group: PreferencesPaneGroup {
    switch self {
    case .appearance, .layout, .content, .behavior: return .dock
    case .general, .profiles, .privacy, .backups: return .application
    }
  }

  /// What a control on this pane changes unless the row says otherwise.
  var defaultScope: PreferencesScope {
    group == .dock ? .dock : .application
  }

  /// Subtitle under the pane title. Naming the scope in the header is what the
  /// old layout never did: "Saved themes" and "Clear Recent Files history" sat
  /// inside one dock's tab while editing app-wide state.
  var subtitle: String {
    switch self {
    case .appearance: return "How this dock looks."
    case .layout: return "Icon size, spacing, and magnification."
    case .content: return "What this dock shows, and in which order."
    case .behavior: return "Hiding, fullscreen, and Quick Launch."
    case .general: return "Shortcuts and startup, for every profile."
    case .profiles: return "Activation rules for the active profile."
    case .privacy: return "The macOS permissions FreeDock asks for."
    case .backups: return "Export, import, and restore your configuration."
    }
  }

  /// Sidebar glyph — the icon the old section headers asked for and never drew.
  var symbol: String {
    switch self {
    case .appearance: return "paintpalette"
    case .layout: return "square.grid.2x2"
    case .content: return "list.bullet.rectangle"
    case .behavior: return "arrow.up.left.and.arrow.down.right"
    case .general: return "keyboard"
    case .profiles: return "person.crop.rectangle.stack"
    case .privacy: return "lock.shield"
    case .backups: return "externaldrive"
    }
  }
}

enum PreferencesPaneGroup: Hashable {
  case dock
  case application

  func heading(dockName: String?) -> String {
    switch self {
    case .dock: return (dockName ?? "Dock").uppercased()
    case .application: return "APP"
    }
  }
}

/// How far a setting reaches. A chip is drawn only where a row escapes its
/// pane's default scope, so a dock pane does not repeat "This dock" on every row
/// while the few controls that reach further still say so.
enum PreferencesScope: String, Hashable, Sendable {
  case dock
  case allDocks
  case profile
  case application

  var label: String {
    switch self {
    case .dock: return "This dock"
    case .allDocks: return "All docks"
    case .profile: return "Profile"
    case .application: return "All profiles"
    }
  }

  func needsChip(in pane: PreferencesPane) -> Bool {
    self != pane.defaultScope
  }
}
