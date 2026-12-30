import Darwin
import Foundation
import OSLog

enum ConfigLoadSource: Equatable {
  case primary
  case backup(Int)
  case fresh
}

/// Bytes on disk that no longer decode as a config are the only record of some
/// state we are about to overwrite, so copy them aside first. Applies to a
/// primary found corrupt at launch and to one that turns corrupt while running.
enum ConfigQuarantine {
  static func quarantineUndecodable(at url: URL) {
    guard let data = try? Data(contentsOf: url), (try? ConfigFileCodec.decode(data)) == nil else {
      return
    }
    let stamp = Int(Date().timeIntervalSince1970)
    let name = url.lastPathComponent + ".corrupt-\(stamp)"
    let destination = url.deletingLastPathComponent().appendingPathComponent(name)
    do {
      try FileManager.default.copyItem(at: url, to: destination)
    } catch {
      os_log(
        .error,
        "[FreeDock] Corrupt config preservation error: %{public}@",
        error.localizedDescription
      )
    }
  }
}

@MainActor
final class ConfigManager {
  static let backupGenerationCount = 3

  let configPath: URL
  let loadedFromDisk: Bool
  let loadSource: ConfigLoadSource
  private let backupPaths: [URL]
  private let writer: ConfigDiskWriter
  private var pendingSave: Task<Void, Never>?
  private var pendingHistorySave: Task<Void, Never>?
  private var saveRevision: UInt64 = 0

  var config: AppConfig

  init(configPath: URL) {
    self.configPath = configPath
    backupPaths = Self.makeBackupPaths(for: configPath)
    writer = ConfigDiskWriter(configPath: configPath, backupPaths: backupPaths)

    ConfigQuarantine.quarantineUndecodable(at: configPath)
    let candidates: [(URL, ConfigLoadSource)] =
      [(configPath, .primary)]
      + backupPaths.enumerated().map { ($0.element, .backup($0.offset)) }
    if let loaded = candidates.lazy.compactMap({ url, source in
      Self.decodeConfig(at: url).map { ($0, source) }
    }).first {
      config = ConfigLocalStorage.hydrate(loaded.0, at: configPath)
      loadSource = loaded.1
      loadedFromDisk = true
    } else {
      config = AppConfig()
      loadSource = .fresh
      loadedFromDisk = false
    }
  }

  nonisolated static func load(from path: URL) -> AppConfig {
    ConfigLocalStorage.hydrate(decodeConfig(at: path) ?? AppConfig(), at: path)
  }

  func saveHistory() {
    saveRevision += 1
    let revision = saveRevision
    let history = DockHistory(
      recentApplications: config.recentApplications, recentFiles: config.recentFiles)
    let writer = writer
    pendingHistorySave = Task.detached { await writer.saveHistory(history, revision: revision) }
  }

  var hasRecoverableBackup: Bool {
    backupPaths.contains { Self.decodeConfig(at: $0) != nil }
  }

  func save() {
    scheduleSave(debounce: 0.5, waitForCompletion: false)
  }

  /// Enqueue an immediate write without blocking AppKit. Preserve ordering
  /// for workflows such as backup-before-import.
  func saveNow() {
    scheduleSave(debounce: nil, waitForCompletion: false)
  }

  /// Synchronous flush is reserved for process termination and test fixtures.
  func saveImmediately() {
    scheduleSave(debounce: nil, waitForCompletion: true)
  }

  /// Enqueue a write of the current config. A non-nil `debounce` coalesces
  /// rapid edits and lets a newer save cancel this one before it writes;
  /// immediate saves run even after being cancelled so the writer still sees
  /// every revision in order and backup rotation stays correct.
  /// `waitForCompletion` blocks on the write and flushes pending history first.
  private func scheduleSave(debounce: TimeInterval?, waitForCompletion: Bool) {
    saveRevision += 1
    let revision = saveRevision
    pendingSave?.cancel()
    let previous = pendingSave
    let snapshot = config
    let writer = writer
    if waitForCompletion {
      let pendingHistory = pendingHistorySave
      let completion = DispatchSemaphore(value: 0)
      Task.detached {
        await previous?.value
        await pendingHistory?.value
        await writer.save(snapshot, revision: revision)
        completion.signal()
      }
      completion.wait()
      return
    }
    pendingSave = Task.detached(priority: .utility) {
      if let debounce {
        do { try await Task.sleep(nanoseconds: UInt64(debounce * 1_000_000_000)) } catch {
          return
        }
        await previous?.value
        guard !Task.isCancelled else { return }
      } else {
        await previous?.value
      }
      await writer.save(snapshot, revision: revision)
    }
  }

  @discardableResult
  func restoreLatestBackup() async -> Bool {
    pendingSave?.cancel()
    await pendingSave?.value
    let paths = backupPaths
    let restored = await Task.detached(priority: .utility) {
      paths.lazy.compactMap { Self.decodeConfig(at: $0) }.first
    }.value
    guard let restored else { return false }
    config = ConfigLocalStorage.hydrate(restored, at: configPath)
    saveNow()
    await pendingSave?.value
    return true
  }

  func waitForPendingSave() async {
    await pendingSave?.value
    await pendingHistorySave?.value
  }

  nonisolated private static func decodeConfig(at url: URL) -> AppConfig? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return try? ConfigFileCodec.decode(data)
  }

  private static func makeBackupPaths(for configPath: URL) -> [URL] {
    let directory = configPath.deletingLastPathComponent()
    let name = configPath.lastPathComponent
    return (0..<backupGenerationCount).map { generation in
      let suffix = generation == 0 ? ".bak" : ".bak.\(generation)"
      return directory.appendingPathComponent(name + suffix)
    }
  }
}

actor ConfigDiskWriter {
  let configPath: URL
  let backupPaths: [URL]
  private var lastValidData: Data?
  private var latestRevision: UInt64 = 0
  private var latestHistoryRevision: UInt64 = 0

  init(configPath: URL, backupPaths: [URL]) {
    self.configPath = configPath
    self.backupPaths = backupPaths
  }

  func save(_ config: AppConfig, revision: UInt64) {
    guard revision > latestRevision else { return }
    latestRevision = revision
    let performanceInterval = PerformanceTrace.begin("ConfigSave")
    defer { PerformanceTrace.end(performanceInterval) }
    do {
      let historySaved = saveHistory(
        DockHistory(recentApplications: config.recentApplications, recentFiles: config.recentFiles),
        revision: revision)
      // Icon externalising and backup rotation are auxiliary: either may fail
      // (unwritable icons directory, a .bak path that is a directory) and must
      // not stop the primary write below.
      var outgoing = config
      do {
        outgoing = try ConfigLocalStorage.externalized(config, at: configPath)
        if !historySaved {
          // The history file is the documented home for these lists, but when that
          // write fails the primary is the only copy left: do not blank them.
          outgoing.recentFiles = config.recentFiles
          outgoing.recentApplications = config.recentApplications
        }
      } catch {
        os_log(
          .error,
          "[FreeDock] Icon externalising error: %{public}@",
          error.localizedDescription
        )
      }
      let data = try ConfigFileCodec.encodeForStorage(outgoing)
      try FileManager.default.createDirectory(
        at: configPath.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try withExclusiveFileLock {
        let existing = try? Data(contentsOf: configPath)
        guard existing != data else { return }
        // A primary that changed outside this writer and no longer decodes is
        // about to be overwritten, and rotation below is skipped for exactly this
        // case, so copy the bytes aside first: otherwise the newest state is gone
        // from disk entirely (a newer-format build, an iCloud conflict copy, a
        // hand-edit). Quarantine is auxiliary like rotation: never fatal.
        if let existing, existing != lastValidData,
          (try? ConfigFileCodec.decode(existing)) == nil
        {
          ConfigQuarantine.quarantineUndecodable(at: configPath)
        }
        // Decode only when the primary changed outside this writer. This
        // preserves corruption recovery without repeatedly decoding our own writes.
        if let existing,
          existing == lastValidData || (try? ConfigFileCodec.decode(existing)) != nil
        {
          // Rotation is auxiliary: a failure must not stop the primary write.
          do {
            try rotateBackups()
          } catch {
            os_log(
              .error,
              "[FreeDock] Config backup rotation error: %{public}@",
              error.localizedDescription
            )
          }
        }
        try data.write(to: configPath, options: .atomic)
        lastValidData = data
      }
    } catch {
      os_log(
        .error,
        "[FreeDock] Config save error: %{public}@",
        error.localizedDescription
      )
    }
  }

  @discardableResult
  func saveHistory(_ history: DockHistory, revision: UInt64) -> Bool {
    guard revision > latestHistoryRevision else { return true }
    do {
      try ConfigLocalStorage.writeHistory(history, for: configPath)
      latestHistoryRevision = revision
      return true
    } catch {
      os_log(.error, "[FreeDock] History save error: %{public}@", error.localizedDescription)
      return false
    }
  }

  /// Serialises writers across processes: two copies of FreeDock (the installed
  /// app and a dev build) otherwise race on the same file and the last writer
  /// silently wins, dropping the other copy's dock layout.
  private func withExclusiveFileLock(_ body: () throws -> Void) throws {
    let descriptor = open(configPath.path + ".lock", O_CREAT | O_RDWR, 0o600)
    guard descriptor >= 0 else {
      try body()
      return
    }
    defer {
      flock(descriptor, LOCK_UN)
      close(descriptor)
    }
    guard flock(descriptor, LOCK_EX) == 0 else {
      try body()
      return
    }
    try body()
  }

  private func rotateBackups() throws {
    let fileManager = FileManager.default
    if let oldest = backupPaths.last,
      fileManager.fileExists(atPath: oldest.path)
    {
      try fileManager.removeItem(at: oldest)
    }
    if backupPaths.count > 1 {
      for index in stride(
        from: backupPaths.count - 1,
        through: 1,
        by: -1
      ) {
        let source = backupPaths[index - 1]
        let destination = backupPaths[index]
        if fileManager.fileExists(atPath: source.path) {
          try fileManager.moveItem(at: source, to: destination)
        }
      }
    }
    try fileManager.copyItem(at: configPath, to: backupPaths[0])
  }

}
