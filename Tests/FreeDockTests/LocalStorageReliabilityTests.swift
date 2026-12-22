import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Local persistence reliability")
struct LocalStorageReliabilityTests {
  private func directory() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  @Test("History updates do not rewrite configuration or rotate recovery backups")
  func historyIsolation() async throws {
    let dir = try directory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let path = dir.appendingPathComponent("freedock.json")
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Original")])
    manager.saveImmediately()
    var originalDock = try #require(manager.config.docks.first)
    originalDock.name = "Edited"
    manager.config.docks = [originalDock]
    manager.saveImmediately()
    let configData = try Data(contentsOf: path)
    let backup = path.appendingPathExtension("bak")
    let backupData = try Data(contentsOf: backup)
    for index in 0..<5 {
      manager.config.recentApplications = [
        RecentApplicationRecord(
          bundleIdentifier: "test.app", path: "/Applications/Test.app", displayName: "Test",
          lastUsedAt: Date(timeIntervalSince1970: Double(index)))
      ]
      manager.saveHistory()
    }
    await manager.waitForPendingSave()
    #expect(try Data(contentsOf: path) == configData)
    #expect(try Data(contentsOf: backup) == backupData)
    #expect(
      ConfigManager.load(from: path).recentApplications.first?.lastUsedAt
        == Date(timeIntervalSince1970: 4))
  }

  @Test("Local icon references survive reload and portable export embeds the icon")
  func iconRoundTrip() throws {
    let dir = try directory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let path = dir.appendingPathComponent("freedock.json")
    let icon = Data([1, 2, 3, 4])
    let item = DockItem(kind: .application, path: "/Applications/Test.app", customIconData: icon)
    let manager = ConfigManager(configPath: path)
    manager.config = AppConfig(docks: [DockConfig(name: "Icons", items: [item, item.duplicated()])])
    manager.saveImmediately()
    let local = try String(contentsOf: path, encoding: .utf8)
    #expect(!local.contains("customIconData"))
    #expect(local.contains("customIconReference"))
    #expect(
      try FileManager.default.contentsOfDirectory(
        atPath: ConfigLocalStorage.iconsURL(for: path).path
      ).count == 1)
    let loaded = ConfigManager.load(from: path)
    let loadedDock = try #require(loaded.docks.first)
    let loadedItem = try #require(loadedDock.items.first)
    #expect(loadedItem.customIconData == icon)
    let portable = try ConfigFileCodec.encode(loaded)
    #expect(String(decoding: portable, as: UTF8.self).contains("customIconData"))
    #expect(!String(decoding: portable, as: UTF8.self).contains("customIconReference"))
    let decodedPortable = try ConfigFileCodec.decode(portable)
    let portableDock = try #require(decodedPortable.docks.first)
    let portableItem = try #require(portableDock.items.first)
    #expect(portableItem.customIconData == icon)
  }

  @Test("Pinned document bookmarks follow Finder-style renames while the app is running")
  func bookmarkRename() throws {
    let dir = try directory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let source = dir.appendingPathComponent("before.txt")
    try Data("test".utf8).write(to: source)
    let item = DockItem.document(at: source)
    #expect(item.bookmarkData != nil)
    let target = dir.appendingPathComponent("after.txt")
    try FileManager.default.moveItem(at: source, to: target)
    #expect(item.fileURL?.resolvingSymlinksInPath().path == target.resolvingSymlinksInPath().path)
  }

  @Test("Folder drops reject collisions and moving a folder into itself")
  func transferValidation() throws {
    let dir = try directory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let destination = dir.appendingPathComponent("Target")
    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent("file.txt")
    try Data("original".utf8).write(to: file)
    #expect(FolderFileTransfer.transfer([file], destination: destination, copy: true).isEmpty)
    #expect(FileManager.default.fileExists(atPath: file.path))
    #expect(!FolderFileTransfer.validate([file], destination: destination))
    #expect(!FolderFileTransfer.validate([dir], destination: destination))
    #expect(
      try String(contentsOf: destination.appendingPathComponent("file.txt"), encoding: .utf8)
        == "original")
  }

  @Test("External trash emptying only removes the selected user's trash contents")
  func externalTrashIsolation() throws {
    let dir = try directory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let selected = try #require(
      TrashController.externalTrashURLs(volumes: [dir], userID: 123).first)
    let other = dir.appendingPathComponent(".Trashes/999")
    for url in [selected, other] {
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
      try Data("keep scope".utf8).write(to: url.appendingPathComponent("file.txt"))
    }
    #expect(TrashController.emptyTrash(in: [selected]).isEmpty)
    #expect(try FileManager.default.contentsOfDirectory(atPath: selected.path).isEmpty)
    #expect(FileManager.default.fileExists(atPath: other.appendingPathComponent("file.txt").path))
  }

  @MainActor
  @Test("Recent history survives a failed history-file write")
  func historySurvivesHistoryWriteFailure() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "fd-history-failure-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("freedock.json")
    // A directory where the history file should be makes the atomic write throw.
    try FileManager.default.createDirectory(
      at: ConfigLocalStorage.historyURL(for: path), withIntermediateDirectories: true)

    let manager = ConfigManager(configPath: path)
    var config = AppConfig(docks: [DockConfig(name: "Work")])
    config.recentFiles = [
      RecentFileRecord(path: "/tmp/a.txt", displayName: "a.txt", lastOpenedAt: Date())
    ]
    manager.config = config
    manager.saveNow()
    await manager.waitForPendingSave()

    let loaded = ConfigManager.load(from: path)
    #expect(loaded.recentFiles.map(\.path) == ["/tmp/a.txt"])
  }

  @Test("Magnification is bounded and continuous across former cell boundaries")
  func continuousMagnification() {
    for distance in stride(from: -200.0, through: 200.0, by: 4) {
      let scale = DockMagnification.scale(distance: distance, iconSize: 48, peak: 1.75)
      #expect((1...1.75).contains(scale))
      #expect(
        abs(scale - DockMagnification.scale(distance: -distance, iconSize: 48, peak: 1.75))
          < 0.000001)
    }
    let left = DockMagnification.scale(distance: 24 - 0.001, iconSize: 48, peak: 1.75)
    let right = DockMagnification.scale(distance: 24 + 0.001, iconSize: 48, peak: 1.75)
    #expect(abs(left - right) < 0.0001)
  }
}
