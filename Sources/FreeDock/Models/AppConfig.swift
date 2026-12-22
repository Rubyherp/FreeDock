import Foundation

struct AppConfig: Codable, Sendable {
  static let currentFormatVersion = 11

  var profiles: [DockProfile]
  var activeProfileID: UUID
  var recentFiles: [RecentFileRecord]
  var globalShortcuts: GlobalShortcutSettings
  var recentApplications: [RecentApplicationRecord]
  var themes: [DockTheme]
  var lockPositions: Bool

  init(
    docks: [DockConfig] = [],
    recentFiles: [RecentFileRecord] = [],
    globalShortcuts: GlobalShortcutSettings = GlobalShortcutSettings(),
    recentApplications: [RecentApplicationRecord] = [],
    themes: [DockTheme] = [],
    lockPositions: Bool = false
  ) {
    let profile = DockProfile(name: "Default", docks: docks)
    profiles = [profile]
    activeProfileID = profile.id
    self.recentFiles = RecentFileHistoryPlanner.normalized(
      recentFiles,
      limit: RecentFileHistoryPlanner.maximumLimit
    )
    self.globalShortcuts = globalShortcuts
    self.globalShortcuts.reconcileProfiles(profiles)
    self.recentApplications = RecentApplicationHistoryPlanner.normalized(
      recentApplications
    )
    self.themes = themes
    self.lockPositions = lockPositions
  }

  init(
    profiles: [DockProfile],
    activeProfileID: UUID? = nil,
    recentFiles: [RecentFileRecord] = [],
    globalShortcuts: GlobalShortcutSettings = GlobalShortcutSettings(),
    recentApplications: [RecentApplicationRecord] = [],
    themes: [DockTheme] = [],
    lockPositions: Bool = false
  ) {
    let availableProfiles = profiles.isEmpty ? [DockProfile(name: "Default")] : profiles
    self.profiles = availableProfiles
    if let activeProfileID,
      availableProfiles.contains(where: { $0.id == activeProfileID })
    {
      self.activeProfileID = activeProfileID
    } else {
      self.activeProfileID = availableProfiles[0].id
    }
    self.recentFiles = RecentFileHistoryPlanner.normalized(
      recentFiles,
      limit: RecentFileHistoryPlanner.maximumLimit
    )
    self.globalShortcuts = globalShortcuts
    self.globalShortcuts.reconcileProfiles(availableProfiles)
    self.recentApplications = RecentApplicationHistoryPlanner.normalized(
      recentApplications
    )
    self.themes = themes
    self.lockPositions = lockPositions
  }

  var docks: [DockConfig] {
    get {
      profiles.first(where: { $0.id == activeProfileID })?.docks ?? []
    }
    set {
      guard let index = profiles.firstIndex(where: { $0.id == activeProfileID }) else {
        let profile = DockProfile(name: "Default", docks: newValue)
        profiles = [profile]
        activeProfileID = profile.id
        return
      }
      profiles[index].docks = newValue
    }
  }

  var activeProfileName: String {
    profiles.first(where: { $0.id == activeProfileID })?.name ?? "Default"
  }

  private enum CodingKeys: String, CodingKey {
    case formatVersion
    case profiles
    case activeProfileID
    case docks
    case recentFiles
    case globalShortcuts
    case recentApplications
    case themes
    case lockPositions
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    recentFiles = RecentFileHistoryPlanner.normalized(
      container.tolerantArray(RecentFileRecord.self, forKey: .recentFiles),
      limit: RecentFileHistoryPlanner.maximumLimit
    )
    globalShortcuts =
      (try? container.decode(
        GlobalShortcutSettings.self,
        forKey: .globalShortcuts
      )) ?? GlobalShortcutSettings()
    recentApplications = RecentApplicationHistoryPlanner.normalized(
      container.tolerantArray(RecentApplicationRecord.self, forKey: .recentApplications)
    )
    themes = container.tolerantArray(DockTheme.self, forKey: .themes)
    lockPositions = (try? container.decode(Bool.self, forKey: .lockPositions)) ?? false

    // Profiles and legacy docks are decoded one element at a time for the same
    // reason as docks and items: one malformed entry must not fail the config.
    // Tolerance has a floor, though: absent means migrate, unreadable means
    // refuse. Decoding a present-but-damaged `profiles` key down to nothing would
    // quietly become one empty profile, and the next save would make it real.
    if container.contains(.profiles) {
      let decodedProfiles = container.tolerantArray(
        DockProfile.self,
        forKey: .profiles
      )
      guard !decodedProfiles.isEmpty else {
        throw DecodingError.dataCorruptedError(
          forKey: .profiles,
          in: container,
          debugDescription: "profiles key present but no profile could be decoded"
        )
      }
      profiles = decodedProfiles
      let requestedID = try? container.decodeIfPresent(UUID.self, forKey: .activeProfileID)
      if let requestedID,
        decodedProfiles.contains(where: { $0.id == requestedID })
      {
        activeProfileID = requestedID
      } else {
        activeProfileID = decodedProfiles[0].id
      }
      globalShortcuts.reconcileProfiles(profiles)
      return
    }

    let legacyDocks = container.tolerantArray(DockConfig.self, forKey: .docks)
    let migratedProfile = DockProfile(name: "Default", docks: legacyDocks)
    profiles = [migratedProfile]
    activeProfileID = migratedProfile.id
    globalShortcuts.reconcileProfiles(profiles)
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
    try container.encode(profiles, forKey: .profiles)
    try container.encode(activeProfileID, forKey: .activeProfileID)
    try container.encode(recentFiles, forKey: .recentFiles)
    try container.encode(globalShortcuts, forKey: .globalShortcuts)
    try container.encode(recentApplications, forKey: .recentApplications)
    try container.encode(themes, forKey: .themes)
    try container.encode(lockPositions, forKey: .lockPositions)
  }
}

extension AppConfig {
  /// A configuration safe to share: recent files and applications live in
  /// `freedock.history.json` and are never written into an export.
  var portableForExport: AppConfig {
    var copy = self
    copy.recentFiles = []
    copy.recentApplications = []
    return copy
  }
}
