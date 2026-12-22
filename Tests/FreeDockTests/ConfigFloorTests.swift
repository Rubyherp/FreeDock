import Foundation
import Testing

@testable import FreeDock

/// Tolerance has to have a floor. Per-entry tolerance stays — one bad dock, item
/// or profile still costs only itself — but a `profiles` key that says something
/// unreadable must fail the decode, so the corrupt-primary quarantine, the backup
/// fallback and the recovery notice all get a chance to run. Silently becoming a
/// single empty profile is the one outcome that loses everything.
@MainActor
@Suite("Config floor")
struct ConfigFloorTests {
  private func scratchDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("fd-floor-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  private func sampleData() throws -> Data {
    let items = [
      DockItem(kind: .application, path: "/Applications/One.app", label: "One")
    ]
    return try ConfigFileCodec.encode(
      AppConfig(docks: [DockConfig(name: "Work", items: items)])
    )
  }

  private func mutateJSON(
    _ data: Data, _ body: (inout [String: Any]) throws -> Void
  ) throws -> Data {
    var root = try #require(
      try JSONSerialization.jsonObject(with: data) as? [String: Any])
    try body(&root)
    return try JSONSerialization.data(withJSONObject: root)
  }

  private func corruptCopies(in directory: URL) throws -> [URL] {
    try FileManager.default
      .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      .filter { $0.lastPathComponent.hasPrefix("freedock.json.corrupt-") }
  }

  // MARK: - profiles

  @Test("A profiles key that is not an array is refused, not read as empty")
  func profilesOfWrongTypeIsRefused() throws {
    let data = try mutateJSON(sampleData()) { $0["profiles"] = ["nonsense": 1] }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  @Test("An explicitly empty profiles array is refused")
  func emptyProfilesIsRefused() throws {
    let data = try mutateJSON(sampleData()) { $0["profiles"] = [] as [Any] }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  @Test("A profiles array where nothing decodes is refused")
  func allProfilesMalformedIsRefused() throws {
    let data = try mutateJSON(sampleData()) { root in
      root["profiles"] = [["nope": true], ["alsoNope": 2]]
    }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  @Test("One unreadable profile still costs only that profile")
  func oneGoodProfileSurvivesOneBad() throws {
    let data = try mutateJSON(sampleData()) { root in
      var profiles = try #require(root["profiles"] as? [Any])
      profiles.append(["nope": true])
      root["profiles"] = profiles
    }

    let config = try ConfigFileCodec.decode(data)

    #expect(config.profiles.count == 1)
  }

  @Test("A config with no profiles key still migrates legacy docks")
  func absentProfilesMigratesLegacyDocks() throws {
    let legacyDock = try #require(
      try JSONSerialization.jsonObject(with: JSONEncoder().encode(DockConfig(name: "Legacy")))
        as? [String: Any])
    let data = try mutateJSON(sampleData()) { root in
      root.removeValue(forKey: "profiles")
      root["docks"] = [legacyDock]
    }

    let config = try ConfigFileCodec.decode(data)

    #expect(config.profiles.count == 1)
    #expect(config.profiles.first?.docks.first?.name == "Legacy")
  }

  // MARK: - docks

  @Test("A docks key that is not an array is refused, not read as empty")
  func docksOfWrongTypeIsRefused() throws {
    let data = try mutateJSON(sampleData()) { root in
      root["profiles"] = [["name": "Work", "docks": "not-an-array"]]
    }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  @Test("A docks array where no dock decodes is refused")
  func allDocksMalformedIsRefused() throws {
    let data = try mutateJSON(sampleData()) { root in
      root["profiles"] = [["name": "Work", "docks": [["nope": true]]]]
    }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  @Test("An explicitly empty docks array is still a valid profile")
  func emptyDocksIsValid() throws {
    let data = try ConfigFileCodec.encode(
      AppConfig(profiles: [DockProfile(name: "Empty", docks: [])]))

    let config = try ConfigFileCodec.decode(data)

    #expect(config.profiles.first?.docks.isEmpty == true)
  }

  @Test("An items key that is not an array is refused, not read as empty")
  func itemsOfWrongTypeIsRefused() throws {
    let data = try mutateJSON(sampleData()) { root in
      var profiles = try #require(root["profiles"] as? [Any])
      var profile = try #require(profiles.first as? [String: Any])
      var docks = try #require(profile["docks"] as? [Any])
      var dock = try #require(docks.first as? [String: Any])
      dock["items"] = "not-an-array"
      docks[docks.startIndex] = dock
      profile["docks"] = docks
      profiles[profiles.startIndex] = profile
      root["profiles"] = profiles
    }

    #expect(throws: (any Error).self) { try ConfigFileCodec.decode(data) }
  }

  // MARK: - auxiliary collections

  @Test("One malformed theme costs only that theme")
  func malformedThemeCostsOnlyThatTheme() throws {
    let theme = DockTheme(name: "Good", dock: DockConfig(name: "Work"))
    let themeObject = try #require(
      try JSONSerialization.jsonObject(with: JSONEncoder().encode(theme)) as? [String: Any])
    let data = try mutateJSON(sampleData()) { root in
      root["themes"] = [themeObject, ["nope": true]]
    }

    let config = try ConfigFileCodec.decode(data)

    #expect(config.themes.count == 1)
    #expect(config.themes.first?.name == "Good")
  }

  @Test("A missing shortcut key does not discard the per-profile shortcuts")
  func missingShortcutKeepsProfileShortcuts() throws {
    var config = AppConfig(docks: [DockConfig(name: "Work")])
    // The assignment must name the *live* profile: `reconcileProfiles` drops
    // assignments for unknown ids and re-seeds defaults, which would make the
    // count pass whether or not the decode preserved the block.
    // A non-default chord, so surviving the decode is distinguishable from
    // `reconcileProfiles` re-seeding the default for the active profile.
    let custom = GlobalShortcut(keyCode: 38, modifiers: 256 | 2048)  // ⌘⌥J
    config.globalShortcuts = GlobalShortcutSettings(
      profileShortcuts: [
        ProfileShortcutAssignment(profileID: config.activeProfileID, shortcut: custom)
      ]
    )
    let data = try ConfigFileCodec.encode(config)
    let withoutQuickLaunch = try mutateJSON(data) { root in
      var shortcuts = try #require(root["globalShortcuts"] as? [String: Any])
      shortcuts.removeValue(forKey: "quickLaunch")
      root["globalShortcuts"] = shortcuts
    }

    let decoded = try ConfigFileCodec.decode(withoutQuickLaunch)

    #expect(decoded.globalShortcuts.profileShortcuts.first?.shortcut == custom)
  }

  // MARK: - item round trip

  @Test("An encoded item still carries the legacy appPath key")
  func encodedItemWritesLegacyAppPath() throws {
    let item = DockItem(kind: .application, path: "/Applications/One.app", label: "One")
    let data = try JSONEncoder().encode(item)
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(object["appPath"] as? String == "/Applications/One.app")
  }

  // MARK: - save path

  @Test("A primary that turns undecodable while running is quarantined before the save")
  func undecodablePrimaryIsQuarantinedOnSave() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")

    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Saved")])
    manager.saveImmediately()

    // Out-of-band corruption after the manager has a valid snapshot in hand.
    let garbage = Data("{\"profiles\": [ this is not json".utf8)
    try garbage.write(to: path)

    manager.config = AppConfig(docks: [DockConfig(name: "Rescued")])
    manager.saveImmediately()

    let copies = try corruptCopies(in: directory)
    let copy = try #require(copies.first)
    #expect(try Data(contentsOf: copy) == garbage)
    #expect(try ConfigFileCodec.decode(Data(contentsOf: path)).docks.first?.name == "Rescued")
  }
}
