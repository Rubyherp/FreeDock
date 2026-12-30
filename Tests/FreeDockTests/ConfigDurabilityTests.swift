import Foundation
import Testing

@testable import FreeDock

/// Covers the two data-safety guarantees added after the review:
/// one malformed entry costs that entry (not the config), and a failing
/// auxiliary step during save costs the auxiliary step (not the write).
@MainActor
@Suite("Config durability")
struct ConfigDurabilityTests {
  private func scratchDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("fd-durability-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  private func sampleData(labels: [String] = ["One", "Two"]) throws -> Data {
    let items = labels.map {
      DockItem(kind: .application, path: "/Applications/\($0).app", label: $0)
    }
    return try ConfigFileCodec.encode(
      AppConfig(docks: [DockConfig(name: "Work", items: items)]))
  }

  /// Applies `body` to the parsed JSON tree and re-serialises it, so tests can
  /// inject entries a `Codable` model would never produce.
  private func mutateJSON(
    _ data: Data, _ body: (inout [String: Any]) throws -> Void
  ) throws -> Data {
    var root = try #require(
      try JSONSerialization.jsonObject(with: data) as? [String: Any])
    try body(&root)
    return try JSONSerialization.data(withJSONObject: root)
  }

  /// Edits the first profile's `docks` array with values of any JSON shape.
  private func withRawDocks(
    _ root: inout [String: Any], _ body: (inout [Any]) throws -> Void
  ) throws {
    var profiles = try #require(root["profiles"] as? [Any])
    var profile = try #require(profiles.first as? [String: Any])
    var docks = try #require(profile["docks"] as? [Any])
    try body(&docks)
    profile["docks"] = docks
    profiles[profiles.startIndex] = profile
    root["profiles"] = profiles
  }

  /// Edits the first dock's `items` array inside `docks`.
  private func withRawItems(
    _ docks: inout [Any], _ body: (inout [Any]) throws -> Void
  ) throws {
    var dock = try #require(docks.first as? [String: Any])
    var items = try #require(dock["items"] as? [Any])
    try body(&items)
    dock["items"] = items
    docks[docks.startIndex] = dock
  }

  private func corruptCopies(in directory: URL) throws -> [URL] {
    try FileManager.default
      .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      .filter { $0.lastPathComponent.hasPrefix("freedock.json.corrupt-") }
  }

  /// Required first dock, so a decode that loses everything fails the test
  /// instead of trapping on an empty array.
  private func firstDock(_ config: AppConfig) throws -> DockConfig {
    try #require(config.profiles.first?.docks.first)
  }

  // MARK: - Tolerant decoding

  @Test("A malformed item is skipped and its neighbours survive")
  func malformedItemIsSkipped() throws {
    let data = try mutateJSON(try sampleData()) { root in
      try withRawDocks(&root) { docks in
        try withRawItems(&docks) { items in
          items.insert("garbage", at: 1)
        }
      }
    }

    let config = try ConfigFileCodec.decode(data)
    let dock = try firstDock(config)
    let profile = try #require(config.profiles.first)

    #expect(config.profiles.count == 1)
    #expect(profile.docks.count == 1)
    #expect(dock.items.map { $0.label ?? "" } == ["One", "Two"])
  }

  @Test("A malformed item identifier falls back to a fresh UUID")
  func malformedIdentifierFallsBack() throws {
    let data = try mutateJSON(try sampleData()) { root in
      try withRawDocks(&root) { docks in
        try withRawItems(&docks) { items in
          var item = try #require(items.first as? [String: Any])
          item["id"] = "not-a-uuid"
          items[items.startIndex] = item
        }
      }
    }

    let config = try ConfigFileCodec.decode(data)
    let items = try firstDock(config).items

    #expect(items.count == 2)
    #expect(items.map { $0.label ?? "" } == ["One", "Two"])
    #expect(Set(items.map(\.id)).count == 2)
  }

  @Test("A malformed dock is skipped and the remaining docks survive")
  func malformedDockIsSkipped() throws {
    let data = try mutateJSON(try sampleData()) { root in
      try withRawDocks(&root) { docks in
        docks.append("garbage")
      }
    }

    let config = try ConfigFileCodec.decode(data)
    let dock = try firstDock(config)
    let profile = try #require(config.profiles.first)

    #expect(profile.docks.count == 1)
    #expect(dock.name == "Work")
    #expect(dock.items.count == 2)
  }

  @Test("A malformed recent-file record costs only that record")
  func malformedRecentFileIsSkipped() throws {
    var config = AppConfig(docks: [DockConfig(name: "Work")])
    config.recentFiles = [
      RecentFileRecord(path: "/tmp/a.txt", displayName: "a.txt", lastOpenedAt: Date()),
      RecentFileRecord(path: "/tmp/b.txt", displayName: "b.txt", lastOpenedAt: Date()),
    ]
    var root = try #require(
      try JSONSerialization.jsonObject(with: ConfigFileCodec.encodeForStorage(config))
        as? [String: Any])
    var recent = try #require(root["recentFiles"] as? [Any])
    recent.insert("garbage", at: 1)
    root["recentFiles"] = recent

    let decoded = try ConfigFileCodec.decode(
      try JSONSerialization.data(withJSONObject: root))

    #expect(decoded.recentFiles.count == 2)
  }

  @Test("A malformed profile is skipped and the remaining profiles survive")
  func malformedProfileIsSkipped() throws {
    let data = try mutateJSON(try sampleData()) { root in
      var profiles = try #require(root["profiles"] as? [Any])
      profiles.append("garbage")
      root["profiles"] = profiles
    }

    let config = try ConfigFileCodec.decode(data)
    let dock = try firstDock(config)

    #expect(config.profiles.count == 1)
    #expect(dock.name == "Work")
  }

  @Test("A malformed automation rule is skipped and the profile survives")
  func malformedAutomationRuleIsSkipped() throws {
    let data = try mutateJSON(try sampleData()) { root in
      var profiles = try #require(root["profiles"] as? [Any])
      var profile = try #require(profiles.first as? [String: Any])
      profile["automationRules"] = ["garbage"]
      profiles[profiles.startIndex] = profile
      root["profiles"] = profiles
    }

    let config = try ConfigFileCodec.decode(data)
    let dock = try firstDock(config)
    let profile = try #require(config.profiles.first)

    #expect(config.profiles.count == 1)
    #expect(profile.automationRules.isEmpty)
    #expect(dock.items.count == 2)
  }

  // MARK: - Corrupt primary preservation

  @Test("An undecodable primary is copied aside before the fallback is used")
  func undecodablePrimaryIsPreserved() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    let garbage = Data("{\"profiles\": [ this is not json".utf8)
    try garbage.write(to: path)

    let manager = ConfigManager(configPath: path)

    #expect(!manager.loadedFromDisk)
    let copies = try corruptCopies(in: directory)
    #expect(copies.count == 1)
    let copy = try #require(copies.first)
    #expect(try Data(contentsOf: copy) == garbage)
  }

  @Test("A valid primary is not copied aside")
  func validPrimaryIsNotCopied() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")

    let first = ConfigManager(configPath: path)
    first.config = AppConfig(docks: [DockConfig(name: "Saved")])
    first.saveImmediately()

    let second = ConfigManager(configPath: path)

    #expect(second.loadedFromDisk)
    #expect(try corruptCopies(in: directory).isEmpty)
  }

  @Test("An item skipped on decode does not cost the rest of the file on reload")
  func reloadAfterSkippingKeepsRemainingItems() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    let damaged = try mutateJSON(try sampleData()) { root in
      try withRawDocks(&root) { docks in
        try withRawItems(&docks) { items in
          items.insert("garbage", at: 0)
        }
      }
    }
    try damaged.write(to: path)

    let manager = ConfigManager(configPath: path)

    #expect(manager.loadedFromDisk)
    #expect(manager.config.docks.first?.items.map { $0.label ?? "" } == ["One", "Two"])
    #expect(try corruptCopies(in: directory).isEmpty)
  }

  // MARK: - Save durability

  @Test("An icon externalising failure does not block the primary write")
  func externaliseFailureStillWrites() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    // A regular file where the icons directory belongs makes externalising throw.
    try Data("not a directory".utf8).write(to: ConfigLocalStorage.iconsURL(for: path))

    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [
      DockConfig(
        name: "Icons",
        items: [
          DockItem(
            kind: .application, path: "/Applications/One.app",
            customIconData: Data([1, 2, 3]))
        ])
    ])
    manager.saveImmediately()

    let loaded = ConfigManager.load(from: path)
    #expect(loaded.docks.first?.name == "Icons")
    #expect(loaded.docks.first?.items.first?.customIconData == Data([1, 2, 3]))
  }

  @Test("A backup rotation failure does not block the primary write")
  func rotationFailureStillWrites() async throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    // Rotation must fail: /dev/null is not a directory, so the backup copy throws.
    let writer = ConfigDiskWriter(
      configPath: path,
      backupPaths: [URL(fileURLWithPath: "/dev/null/freedock.json.bak")])

    await writer.save(AppConfig(docks: [DockConfig(name: "v1")]), revision: 1)
    await writer.save(AppConfig(docks: [DockConfig(name: "v2")]), revision: 2)

    #expect(ConfigManager.load(from: path).docks.first?.name == "v2")
  }
}
