import AppKit
import Combine

@MainActor
final class TrashMonitor: ObservableObject {
  static let shared = TrashMonitor()

  @Published private(set) var isEmpty = true
  private var sources: [DispatchSourceFileSystemObject] = []
  private let scanQueue = DispatchQueue(label: "com.freedock.trash", qos: .utility)
  private var scanRevision = 0

  private init() {
    refresh()
    startMonitoring()
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(reconnect),
      name: NSWorkspace.didWakeNotification, object: nil
    )
    NotificationCenter.default.addObserver(
      self, selector: #selector(reconnect),
      name: NSApplication.didBecomeActiveNotification, object: nil
    )
    for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(reconnect), name: name, object: nil)
    }
  }

  @objc private func reconnect() {
    for source in sources { source.cancel() }
    sources.removeAll()
    startMonitoring()
    refresh()
  }

  private func startMonitoring() {
    for url in TrashController.monitoringURLs {
      let descriptor = open(url.path, O_EVTONLY)
      guard descriptor >= 0 else { continue }
      let source = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: descriptor,
        eventMask: [.write, .delete, .rename, .revoke],
        queue: .main
      )
      source.setCancelHandler { close(descriptor) }
      source.setEventHandler { [weak self] in
        Task { @MainActor [weak self] in
          guard let self else { return }
          self.reconnect()
        }
      }
      sources.append(source)
      source.resume()
    }
  }

  func refresh() {
    scanRevision += 1
    let revision = scanRevision
    let urls = TrashController.trashURLs
    scanQueue.async { [weak self] in
      let empty = urls.allSatisfy { url in
        FileManager.default.enumerator(
          at: url, includingPropertiesForKeys: nil,
          options: [.skipsSubdirectoryDescendants, .skipsPackageDescendants])?.nextObject() == nil
      }
      Task { @MainActor [weak self] in
        guard let self, revision == self.scanRevision else { return }
        if self.isEmpty != empty { self.isEmpty = empty }
      }
    }
  }
}

enum TrashController {
  static var externalTrashURLs: [URL] {
    externalTrashURLs(
      volumes: FileManager.default.mountedVolumeURLs(
        includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? [], userID: getuid())
  }

  static func externalTrashURLs(volumes: [URL], userID: uid_t) -> [URL] {
    volumes.filter { $0.path != "/" && $0.path != "/System/Volumes/Data" }
      .map { $0.appendingPathComponent(".Trashes/\(userID)", isDirectory: true) }
  }

  static var trashURLs: [URL] {
    ([trashURL].compactMap { $0 } + externalTrashURLs)
      .filter { FileManager.default.fileExists(atPath: $0.path) }
  }

  static var monitoringURLs: [URL] {
    ([trashURL].compactMap { $0 } + externalTrashURLs).map { url in
      var existing = url
      while !FileManager.default.fileExists(atPath: existing.path), existing.path != "/" {
        existing.deleteLastPathComponent()
      }
      return existing
    }
  }
  static var trashURL: URL? {
    FileManager.default.urls(
      for: .trashDirectory,
      in: .userDomainMask
    ).first?.standardizedFileURL
  }

  static func canRecycle(_ urls: [URL]) -> Bool {
    guard !urls.isEmpty else { return false }
    let trashPaths = trashURLs.map(\.path)
    return urls.allSatisfy {
      let path = $0.standardizedFileURL.path
      return $0.isFileURL
        && FileManager.default.fileExists(atPath: path)
        && !trashPaths.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
  }

  @MainActor
  static func recycle(
    _ urls: [URL],
    completion: @escaping @MainActor @Sendable (String?) -> Void
  ) -> Bool {
    guard canRecycle(urls) else { return false }
    NSWorkspace.shared.recycle(urls) { _, error in
      let errorMessage = error?.localizedDescription
      Task { @MainActor in
        TrashMonitor.shared.refresh()
        completion(errorMessage)
      }
    }
    return true
  }

  static func emptyTrash() -> [Error] {
    emptyTrash(in: trashURLs)
  }

  static func emptyTrash(in directories: [URL]) -> [Error] {
    var errors: [Error] = []
    for trashURL in directories {
      do {
        let contents = try FileManager.default.contentsOfDirectory(
          at: trashURL, includingPropertiesForKeys: nil)
        for url in contents {
          do {
            try FileManager.default.removeItem(at: url)
          } catch {
            errors.append(error)
          }
        }
      } catch { errors.append(error) }
    }
    return errors
  }
}
