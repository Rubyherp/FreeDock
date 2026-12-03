import AppKit
import Combine

@MainActor
final class TrashMonitor: ObservableObject {
  static let shared = TrashMonitor()

  @Published private(set) var isEmpty = true
  private var source: DispatchSourceFileSystemObject?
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
  }

  @objc private func reconnect() {
    source?.cancel()
    source = nil
    startMonitoring()
    refresh()
  }

  private func startMonitoring() {
    guard let url = TrashController.trashURL else { return }
    let descriptor = open(url.path, O_EVTONLY)
    guard descriptor >= 0 else { return }
    let source = DispatchSource.makeFileSystemObjectSource(
      fileDescriptor: descriptor,
      eventMask: [.write, .delete, .rename, .revoke],
      queue: .main
    )
    source.setCancelHandler { close(descriptor) }
    source.setEventHandler { [weak self, weak source] in
      let events = source?.data ?? []
      Task { @MainActor [weak self] in
        guard let self else { return }
        if !events.intersection([.delete, .rename, .revoke]).isEmpty {
          self.reconnect()
        } else {
          self.refresh()
        }
      }
    }
    self.source = source
    source.resume()
  }

  func refresh() {
    scanRevision += 1
    let revision = scanRevision
    let url = TrashController.trashURL
    scanQueue.async { [weak self] in
      let empty =
        url.flatMap {
          FileManager.default.enumerator(
            at: $0, includingPropertiesForKeys: nil,
            options: [.skipsSubdirectoryDescendants, .skipsPackageDescendants])
        }?.nextObject() == nil
      Task { @MainActor [weak self] in
        guard let self, revision == self.scanRevision else { return }
        if self.isEmpty != empty { self.isEmpty = empty }
      }
    }
  }
}

enum TrashController {
  static var trashURL: URL? {
    FileManager.default.urls(
      for: .trashDirectory,
      in: .userDomainMask
    ).first?.standardizedFileURL
  }

  static func canRecycle(_ urls: [URL]) -> Bool {
    guard !urls.isEmpty else { return false }
    let trashPath = trashURL?.path
    return urls.allSatisfy {
      let path = $0.standardizedFileURL.path
      return $0.isFileURL
        && FileManager.default.fileExists(atPath: path)
        && path != trashPath
        && !(trashPath.map { path.hasPrefix($0 + "/") } ?? false)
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
    guard let trashURL,
      let contents = try? FileManager.default.contentsOfDirectory(
        at: trashURL,
        includingPropertiesForKeys: nil,
        options: []
      )
    else { return [] }
    var errors: [Error] = []
    for url in contents {
      do {
        try FileManager.default.removeItem(at: url)
      } catch {
        errors.append(error)
      }
    }
    return errors
  }
}
