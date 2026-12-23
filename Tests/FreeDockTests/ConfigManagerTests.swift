import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Config manager")
struct ConfigManagerTests {
  @Test("Immediate background saves preserve import ordering and backups")
  func backgroundSaveOrdering() async throws {
    let directory = try makeTemporaryDirectory("save-order")
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Before import")])
    manager.saveNow()
    manager.config = AppConfig(docks: [DockConfig(name: "Imported")])
    manager.saveNow()
    await manager.waitForPendingSave()
    #expect(ConfigManager.load(from: path).docks.first?.name == "Imported")
    #expect(
      ConfigManager.load(from: path.appendingPathExtension("bak")).docks.first?.name
        == "Before import")
  }

  @Test("Debounced save writes the captured config once the delay elapses")
  func debouncedSaveWrites() async throws {
    let directory = try makeTemporaryDirectory("save-debounced")
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Debounced")])
    manager.save()
    await manager.waitForPendingSave()
    let saved = try #require(ConfigManager.load(from: path).docks.first)
    #expect(saved.name == "Debounced")
  }

  @Test("An immediate save supersedes a pending debounced save")
  func debouncedSaveSuperseded() async throws {
    let directory = try makeTemporaryDirectory("save-superseded")
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Debounced")])
    manager.save()
    manager.config = AppConfig(docks: [DockConfig(name: "Immediate")])
    manager.saveNow()
    await manager.waitForPendingSave()
    let saved = try #require(ConfigManager.load(from: path).docks.first)
    #expect(saved.name == "Immediate")
  }

  @Test("ConfigManager saves and reloads config")
  func saveAndLoad() throws {
    let tempDir = try makeTemporaryDirectory("config-save")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let mgr = ConfigManager(configPath: path)
    #expect(!mgr.loadedFromDisk)
    mgr.config = AppConfig(docks: [DockConfig(name: "Saved")])
    mgr.save()
    mgr.saveImmediately()

    let loader = ConfigManager(configPath: path)
    #expect(loader.loadedFromDisk)
    #expect(loader.config.docks.count == 1)
    let dock = try #require(loader.config.docks.first)
    #expect(dock.name == "Saved")
  }

  @Test("Backup file is created on save")
  func backupCreated() throws {
    let tempDir = try makeTemporaryDirectory("config-backup")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let backupPath = tempDir.appendingPathComponent("freedock.json.bak")

    let mgr = ConfigManager(configPath: path)
    mgr.config = AppConfig(docks: [DockConfig(name: "v1")])
    mgr.saveImmediately()
    mgr.config = AppConfig(docks: [DockConfig(name: "v2")])
    mgr.saveImmediately()

    let backupData = try Data(contentsOf: backupPath)
    let backup = try JSONDecoder().decode(AppConfig.self, from: backupData)
    let backupDock = try #require(backup.docks.first)
    #expect(backupDock.name == "v1")
  }

  @Test("Load returns empty config for missing file")
  func missingFile() throws {
    let tempDir = try makeTemporaryDirectory("config-missing")
    defer { try? FileManager.default.removeItem(at: tempDir) }
    let path = tempDir.appendingPathComponent("nonexistent.json")
    let mgr = ConfigManager(configPath: path)
    #expect(!mgr.loadedFromDisk)
    #expect(mgr.config.docks.isEmpty)
  }

  @Test("ConfigManager keeps three rotating backup generations")
  func rotatingBackups() throws {
    let tempDir = try makeTemporaryDirectory("config-rotating")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    for version in 1...4 {
      manager.config = AppConfig(docks: [
        DockConfig(name: "v\(version)")
      ])
      manager.saveImmediately()
    }

    let names = try [".bak", ".bak.1", ".bak.2"].map { suffix in
      let data = try Data(contentsOf: URL(fileURLWithPath: path.path + suffix))
      let decoded = try ConfigFileCodec.decode(data)
      return try #require(decoded.docks.first).name
    }
    #expect(names == ["v3", "v2", "v1"])
  }

  @Test("ConfigManager recovers from the newest valid backup")
  func recoversFromBackup() throws {
    let tempDir = try makeTemporaryDirectory("config-recovery")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Working")])
    manager.saveImmediately()
    manager.config = AppConfig(docks: [DockConfig(name: "Current")])
    manager.saveImmediately()
    try Data("not json".utf8).write(to: path)

    let recovered = ConfigManager(configPath: path)
    #expect(recovered.loadedFromDisk)
    #expect(recovered.loadSource == .backup(0))
    let recoveredDock = try #require(recovered.config.docks.first)
    #expect(recoveredDock.name == "Working")
  }

  @Test("ConfigManager skips corrupt backup generations")
  func skipsCorruptBackups() throws {
    let tempDir = try makeTemporaryDirectory("config-corrupt-backup")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    for version in 1...3 {
      manager.config = AppConfig(docks: [DockConfig(name: "v\(version)")])
      manager.saveImmediately()
    }
    try Data("corrupt primary".utf8).write(to: path)
    try Data("corrupt newest backup".utf8).write(
      to: URL(fileURLWithPath: path.path + ".bak")
    )

    let recovered = ConfigManager(configPath: path)
    #expect(recovered.loadSource == .backup(1))
    let recoveredDock = try #require(recovered.config.docks.first)
    #expect(recoveredDock.name == "v1")
  }

  @Test("Saving after corruption preserves the valid backup")
  func corruptPrimaryIsNotRotated() throws {
    let tempDir = try makeTemporaryDirectory("config-preserve-backup")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Safe")])
    manager.saveImmediately()
    manager.config = AppConfig(docks: [DockConfig(name: "Current")])
    manager.saveImmediately()
    try Data("corrupt".utf8).write(to: path)

    let recovered = ConfigManager(configPath: path)
    recovered.saveImmediately()

    let backup = try ConfigFileCodec.decode(
      Data(
        contentsOf: URL(fileURLWithPath: path.path + ".bak")
      ))
    let backupDock = try #require(backup.docks.first)
    #expect(backupDock.name == "Safe")
    let reloadedDock = try #require(ConfigManager.load(from: path).docks.first)
    #expect(reloadedDock.name == "Safe")
  }

  @Test("Manual restore persists the latest working backup")
  func manualRestore() async throws {
    let tempDir = try makeTemporaryDirectory("config-restore")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path = tempDir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Previous")])
    manager.saveImmediately()
    manager.config = AppConfig(docks: [DockConfig(name: "Current")])
    manager.saveImmediately()

    #expect(await manager.restoreLatestBackup())
    let restoredDock = try #require(manager.config.docks.first)
    #expect(restoredDock.name == "Previous")
    let reloadedDock = try #require(ConfigManager.load(from: path).docks.first)
    #expect(reloadedDock.name == "Previous")
  }

  @Test("ConfigManager creates a missing configuration directory")
  func createsMissingDirectory() throws {
    let tempDir = try makeTemporaryDirectory("config-create-dir")
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let path =
      tempDir
      .appendingPathComponent("nested")
      .appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Saved")])
    manager.saveImmediately()

    #expect(FileManager.default.fileExists(atPath: path.path))
    let savedDock = try #require(ConfigManager.load(from: path).docks.first)
    #expect(savedDock.name == "Saved")
  }
}
