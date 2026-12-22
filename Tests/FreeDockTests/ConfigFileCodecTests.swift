import Foundation
import Testing

@testable import FreeDock

@Suite("Configuration file codec")
struct ConfigFileCodecTests {
  @Test("Portable configuration keeps profiles and docks but not recent history")
  func portableConfigurationDropsHistory() throws {
    let firstDock = DockConfig(name: "Work")
    let secondDock = DockConfig(name: "Reference")
    let firstProfile = DockProfile(name: "Office", docks: [firstDock])
    let secondProfile = DockProfile(name: "Research", docks: [secondDock])
    let record = RecentFileRecord(
      path: "/tmp/FreeDock Notes.txt",
      displayName: "FreeDock Notes",
      lastOpenedAt: Date(timeIntervalSince1970: 42)
    )
    var config = AppConfig(
      profiles: [firstProfile, secondProfile],
      activeProfileID: secondProfile.id,
      recentFiles: [record],
      themes: [DockTheme(name: "Work Glass", dock: firstDock)],
      lockPositions: true
    )
    config.recentApplications = [
      RecentApplicationRecord(
        bundleIdentifier: "com.example.private", path: "/Applications/Private.app",
        displayName: "Private", lastUsedAt: Date(timeIntervalSince1970: 42))
    ]

    let portable = config.portableForExport
    let decoded = try ConfigFileCodec.decode(ConfigFileCodec.encode(portable))

    #expect(portable.profiles.count == 2)
    #expect(portable.recentFiles.isEmpty)
    #expect(portable.recentApplications.isEmpty)
    #expect(decoded.profiles.map { $0.name } == ["Office", "Research"])
    #expect(
      decoded.profiles.flatMap { $0.docks }.map { $0.name }
        == ["Work", "Reference"])
    #expect(decoded.activeProfileID == secondProfile.id)
    #expect(decoded.recentFiles.isEmpty)
    #expect(decoded.recentApplications.isEmpty)
    #expect(decoded.themes.map(\.name) == ["Work Glass"])
    #expect(decoded.lockPositions)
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
