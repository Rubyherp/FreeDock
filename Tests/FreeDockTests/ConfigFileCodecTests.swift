import Foundation
import Testing

@testable import FreeDock

@Suite("Configuration file codec")
struct ConfigFileCodecTests {
  @Test("Portable configuration preserves the layout and excludes both kinds of recent activity")
  func roundTrip() throws {
    let firstDock = DockConfig(name: "Work")
    let secondDock = DockConfig(name: "Reference")
    let firstProfile = DockProfile(name: "Office", docks: [firstDock])
    let secondProfile = DockProfile(name: "Research", docks: [secondDock])
    let recentURL = URL(fileURLWithPath: "/tmp/FreeDock Notes.txt")
    let record = RecentFileRecord(
      path: recentURL.path,
      displayName: "FreeDock Notes",
      lastOpenedAt: Date(timeIntervalSince1970: 42)
    )
    let app = RecentApplicationRecord(
      bundleIdentifier: "com.example.private", path: "/Applications/Private.app",
      displayName: "Private", lastUsedAt: Date(timeIntervalSince1970: 43))
    let config = AppConfig(
      profiles: [firstProfile, secondProfile],
      activeProfileID: secondProfile.id,
      recentFiles: [record],
      recentApplications: [app],
      themes: [DockTheme(name: "Work Glass", dock: firstDock)],
      lockPositions: true
    )

    let data = try ConfigFileCodec.encode(config)
    let json = String(decoding: data, as: UTF8.self)
    #expect(!json.contains("FreeDock Notes"))
    #expect(!json.contains("Private.app"))
    #expect(!json.contains(app.bundleIdentifier))
    let decoded = try ConfigFileCodec.decode(data)

    #expect(decoded.profiles.map { $0.name } == ["Office", "Research"])
    #expect(
      decoded.profiles.flatMap { $0.docks }.map { $0.name }
        == ["Work", "Reference"]
    )
    #expect(decoded.activeProfileID == secondProfile.id)
    #expect(decoded.recentFiles.isEmpty)
    #expect(decoded.recentApplications.isEmpty)
    #expect(decoded.themes.map(\.name) == ["Work Glass"])
    #expect(decoded.lockPositions)

    let local = try ConfigFileCodec.decode(ConfigFileCodec.encodeForStorage(config))
    #expect(local.recentFiles == [record])
    #expect(local.recentApplications == [app])
  }

  @Test("Import keeps local activity with both current and legacy exports")
  func importPreservesHistory() throws {
    let local = AppConfig(
      recentFiles: [RecentFileRecord(path: "/tmp/Local.txt", lastOpenedAt: .distantPast)],
      recentApplications: [
        RecentApplicationRecord(
          bundleIdentifier: "com.example.local", path: "/Applications/Local.app",
          displayName: "Local", lastUsedAt: .distantPast)
      ])
    var other = AppConfig(docks: [DockConfig(name: "Imported")])
    other.recentFiles = [RecentFileRecord(path: "/tmp/Other.txt", lastOpenedAt: .distantPast)]
    other.recentApplications = [
      RecentApplicationRecord(
        bundleIdentifier: "com.example.other", path: "/Applications/Other.app",
        displayName: "Other", lastUsedAt: .distantPast)
    ]
    let legacy = try JSONEncoder().encode(other)
    for data in [legacy, try ConfigFileCodec.encode(other)] {
      let imported = try ConfigFileCodec.decodeForImport(data, keepingHistoryOf: local)
      #expect(imported.docks.first?.name == "Imported")
      #expect(imported.recentFiles == local.recentFiles)
      #expect(imported.recentApplications == local.recentApplications)
    }
  }

  @Test("Artwork-heavy configurations and profiles round-trip beyond the old 5 MiB limit")
  func largePortableFiles() throws {
    let icon = Data(repeating: 42, count: 49_977)
    let items = (0..<84).map {
      DockItem(kind: .application, path: "/Applications/Demo\($0).app", customIconData: icon)
    }
    let profile = DockProfile(name: "Work", docks: [DockConfig(name: "Apps", items: items)])
    let configData = try ConfigFileCodec.encode(AppConfig(profiles: [profile]))
    let archive = DockProfileArchive(profile: profile, shortcut: nil)
    let profileData = try ProfileFileCodec.encode(archive)
    #expect(configData.count > 5 * 1_024 * 1_024)
    #expect(profileData.count > 5 * 1_024 * 1_024)
    #expect(try ConfigFileCodec.decode(configData).profiles == [profile])
    #expect(try ProfileFileCodec.decode(profileData).profile == profile)
  }

  @Test("Both exports reject oversized JSON after artwork is encoded")
  func oversizedPortableFiles() throws {
    // Base64 expands the raw bytes to the limit before any layout metadata is added.
    let icon = Data(count: ConfigFileCodec.maximumByteCount / 4 * 3)
    let item = DockItem(kind: .application, path: "/Applications/App.app", customIconData: icon)
    let profile = DockProfile(name: "Work", docks: [DockConfig(name: "Apps", items: [item])])
    #expect(throws: ConfigFileCodecError.fileTooLarge) {
      try ConfigFileCodec.encode(AppConfig(profiles: [profile]))
    }
    #expect(throws: ProfileFileCodecError.fileTooLarge) {
      try ProfileFileCodec.encode(DockProfileArchive(profile: profile, shortcut: nil))
    }
    #expect(throws: ProfileFileCodecError.fileTooLarge) {
      try ProfileFileCodec.decode(Data(count: ProfileFileCodec.maximumByteCount + 1))
    }
  }

  @Test("Duplicate item identifiers are refused")
  func duplicateItemIdentifiersAreRefused() throws {
    let shared = UUID()
    let items = [
      DockItem(id: shared, kind: .application, path: "/Applications/One.app", label: "One"),
      DockItem(id: shared, kind: .application, path: "/Applications/Two.app", label: "Two"),
    ]
    let data = try ConfigFileCodec.encode(
      AppConfig(docks: [DockConfig(name: "Work", items: items)]))

    #expect(throws: ConfigFileCodecError.duplicateItem) {
      try ConfigFileCodec.decode(data)
    }
  }

  @Test("Legacy configuration defaults dock positions to unlocked")
  func legacyLockPositionsDefault() throws {
    let data = Data(
      """
      {
        "formatVersion": \(AppConfig.currentFormatVersion),
        "recentApplications": []
      }
      """.utf8)

    let decoded = try ConfigFileCodec.decode(data)
    #expect(!decoded.lockPositions)
  }

  @Test("Future configuration formats are rejected")
  func rejectsFutureVersion() throws {
    let data = Data(
      """
      {
        "formatVersion": \(AppConfig.currentFormatVersion + 1),
        "profiles": []
      }
      """.utf8)

    #expect(
      throws: ConfigFileCodecError.unsupportedVersion(
        AppConfig.currentFormatVersion + 1
      )
    ) {
      try ConfigFileCodec.decode(data)
    }
  }

  @Test("Empty and oversized files are rejected before decoding")
  func rejectsInvalidSizes() {
    #expect(throws: ConfigFileCodecError.emptyFile) {
      try ConfigFileCodec.decode(Data())
    }
    #expect(throws: ConfigFileCodecError.fileTooLarge) {
      try ConfigFileCodec.decode(
        Data(count: ConfigFileCodec.maximumByteCount + 1)
      )
    }
  }

  @Test("Duplicate identifiers are rejected")
  func rejectsDuplicateIdentifiers() throws {
    let profileID = UUID()
    let dockID = UUID()
    let duplicateProfiles = AppConfig(
      profiles: [
        DockProfile(id: profileID, name: "One"),
        DockProfile(id: profileID, name: "Two"),
      ]
    )
    #expect(throws: ConfigFileCodecError.duplicateProfile) {
      try ConfigFileCodec.decode(
        ConfigFileCodec.encode(duplicateProfiles)
      )
    }

    let duplicateDocks = AppConfig(
      profiles: [
        DockProfile(
          name: "One",
          docks: [DockConfig(id: dockID, name: "A")]
        ),
        DockProfile(
          name: "Two",
          docks: [DockConfig(id: dockID, name: "B")]
        ),
      ]
    )
    #expect(throws: ConfigFileCodecError.duplicateDock) {
      try ConfigFileCodec.decode(
        ConfigFileCodec.encode(duplicateDocks)
      )
    }

    let themeID = UUID()
    let duplicateThemes = AppConfig(
      themes: [
        DockTheme(
          id: themeID,
          name: "One",
          appearance: .glass,
          surfaceOpacity: 1,
          blurStyle: .regular,
          cornerRadius: 18,
          shadowStrength: 1
        ),
        DockTheme(
          id: themeID,
          name: "Two",
          appearance: .dark,
          surfaceOpacity: 0.8,
          blurStyle: .strong,
          cornerRadius: 22,
          shadowStrength: 1.5
        ),
      ]
    )
    #expect(throws: ConfigFileCodecError.duplicateTheme) {
      try ConfigFileCodec.decode(
        ConfigFileCodec.encode(duplicateThemes)
      )
    }
  }
}
