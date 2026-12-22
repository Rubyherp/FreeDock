import Foundation

/// One searchable row of the settings window.
///
/// Search used to match section titles plus a hand-written keyword string per
/// title, so "Add", "Delete" and "Duplicate" matched nothing while a query like
/// "restore" landed on Backups instead of the button that says Restore. Rows are
/// data now, and the results list names the pane each one lives in.
struct PreferencesRowDescriptor: Hashable, Sendable, Identifiable {
  let title: String
  let pane: PreferencesPane
  let keywords: [String]
  let scope: PreferencesScope

  var id: String { "\(pane.rawValue)/\(title)" }

  init(
    _ title: String,
    in pane: PreferencesPane,
    scope: PreferencesScope? = nil,
    keywords: String = ""
  ) {
    self.title = title
    self.pane = pane
    self.scope = scope ?? pane.defaultScope
    self.keywords = keywords.split(whereSeparator: \.isWhitespace).map(String.init)
  }

  /// Everything a query is matched against: the visible label first, then the
  /// words a person might use instead of it.
  var searchText: String {
    ([title] + keywords).joined(separator: " ")
  }
}

/// A search result: the row, the pane it belongs to, and how well it matched.
struct PreferencesSearchHit: Identifiable, Hashable, Sendable {
  let row: PreferencesRowDescriptor
  let matchedTokens: Int

  var id: String { row.id }
}

/// The settings window's table of contents. Kept as data rather than being
/// derived from the view tree so that search, and any future deep link, can name
/// a row without rendering it.
enum PreferencesCatalog {
  static let rows: [PreferencesRowDescriptor] = [
    // Appearance
    .init("Appearance", in: .appearance, keywords: "style theme glass light dark"),
    .init("Opacity", in: .appearance, keywords: "transparency translucent"),
    .init("Glass blur", in: .appearance, keywords: "blur material frosted"),
    .init("Corner radius", in: .appearance, keywords: "corners rounding shape"),
    .init("Shadow", in: .appearance, keywords: "depth glow"),
    .init(
      "Saved themes", in: .appearance, scope: .application,
      keywords: "theme style reuse library"),
    .init(
      "Save current appearance theme", in: .appearance, scope: .application,
      keywords: "theme add new style"),
    .init(
      "Manage saved themes", in: .appearance, scope: .application,
      keywords: "theme delete rename manage"),

    // Layout
    .init("Icon size", in: .layout, keywords: "size scale pixels bigger smaller"),
    .init("Magnification", in: .layout, keywords: "hover enlarge grow zoom"),
    .init("Magnification scale", in: .layout, keywords: "strength amount zoom"),
    .init("Item spacing", in: .layout, keywords: "gap padding distance"),
    .init("Running indicators", in: .layout, keywords: "dots active open"),
    .init("Display", in: .layout, keywords: "monitor screen placement"),
    .init("Orientation", in: .layout, keywords: "horizontal vertical side"),

    // Content
    .init("Pinned items", in: .content, keywords: "icons apps list order rearrange"),
    .init("Recent & running apps", in: .content, keywords: "dynamic automatic recent"),
    .init("Maximum apps", in: .content, keywords: "limit count number"),
    .init("Trash", in: .content, keywords: "bin delete remove"),
    .init("Recent Files stack", in: .content, keywords: "documents stack files"),
    .init("Downloads stack", in: .content, keywords: "folder downloads stack"),
    .init("Add files or folders", in: .content, keywords: "add new pin insert"),
    .init("Import from macOS Dock", in: .content, keywords: "import migrate copy"),
    .init(
      "Import macOS Dock folders", in: .content,
      keywords: "import macos dock folders stacks"),
    .init(
      "Clear Recent Files history", in: .content, scope: .application,
      keywords: "erase reset recent documents"),

    // Behavior
    .init("Auto-hide at screen edge", in: .behavior, keywords: "hide slide away edge"),
    .init("Hide delay", in: .behavior, keywords: "wait timeout slide"),
    .init("Reveal delay", in: .behavior, keywords: "wait timeout show"),
    .init("Hide in fullscreen apps", in: .behavior, keywords: "fullscreen video games"),
    .init("Reset to defaults", in: .behavior, keywords: "restore defaults reset dock"),
    .init(
      "Copy to other docks", in: .behavior, scope: .profile,
      keywords: "apply duplicate settings other docks"),
    .init(
      "Quick Launch searches all docks", in: .behavior, scope: .profile,
      keywords: "quick launch search scope profile"),

    // General
    .init("Launch at login", in: .general, keywords: "startup login start automatically"),
    .init("Restore Defaults", in: .general, keywords: "reset restore shortcuts defaults"),
    .init("Show or hide docks", in: .general, keywords: "shortcut hotkey global toggle"),
    .init("Quick Launch", in: .general, keywords: "shortcut hotkey global search"),
    .init(
      "Switch profiles", in: .general, scope: .profile,
      keywords: "shortcut hotkey profile per profile"),

    // Profiles
    .init("Add Application", in: .profiles, keywords: "automation rule app activate"),
    .init("Add Display", in: .profiles, keywords: "automation rule display connect"),
    .init(
      "Automation rules", in: .profiles, keywords: "activate switch profile automatically"),

    // Privacy
    .init("Window switching", in: .privacy, keywords: "accessibility permission windows"),
    .init("Window thumbnails", in: .privacy, keywords: "screen recording permission previews"),

    // Backups
    .init(
      "Export configuration", in: .backups, keywords: "save backup file all profiles"),
    .init("Import configuration", in: .backups, keywords: "load restore file"),
    .init(
      "Restore last working configuration", in: .backups,
      keywords: "undo recover previous backup"),
    .init(
      "Export current profile", in: .backups, scope: .profile,
      keywords: "share profile file"),
    .init("Import profile", in: .backups, scope: .profile, keywords: "load profile file"),
  ]

  /// Rows matching `query`, best first.
  ///
  /// Any token may match (OR) and rows that match more tokens rank higher: the
  /// old matcher required every token as a substring of one title, so "size
  /// spacing" found nothing even though both rows exist. An empty or
  /// whitespace-only query returns no hits — the window shows the pane instead.
  static func search(_ query: String) -> [PreferencesSearchHit] {
    let tokens = PreferencesSearchMatcher.tokens(query)
    guard !tokens.isEmpty else { return [] }

    return rows.compactMap { row -> PreferencesSearchHit? in
      let matched = PreferencesSearchMatcher.matchCount(text: row.searchText, tokens: tokens)
      guard matched > 0 else { return nil }
      return PreferencesSearchHit(row: row, matchedTokens: matched)
    }
    .sorted { lhs, rhs in
      if lhs.matchedTokens != rhs.matchedTokens {
        return lhs.matchedTokens > rhs.matchedTokens
      }
      // Then by where the row lives, so results group in sidebar order.
      let l = PreferencesPane.allCases.firstIndex(of: lhs.row.pane) ?? 0
      let r = PreferencesPane.allCases.firstIndex(of: rhs.row.pane) ?? 0
      if l != r { return l < r }
      return lhs.row.title < rhs.row.title
    }
  }

}
