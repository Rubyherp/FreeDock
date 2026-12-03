import Foundation

enum PreferencesPage { case dock, application }

enum DockSettingsTab: String, CaseIterable, Identifiable {
  case appearance = "Appearance"
  case layout = "Layout"
  case content = "Content"
  case behavior = "Behavior"
  var id: String { rawValue }
}

enum AppSettingsTab: String, CaseIterable, Identifiable {
  case general = "General"
  case profiles = "Profiles"
  case privacy = "Privacy"
  case backups = "Backups"
  var id: String { rawValue }
}
