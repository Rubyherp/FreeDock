import AppKit

/// Icon lookup and caching stay on one utility queue. Images are immutable once
/// published; callers resize their SwiftUI Image, never the cached NSImage.
final class FolderIconLoader: @unchecked Sendable {
  static let shared = FolderIconLoader()
  private let queue = DispatchQueue(label: "com.freedock.folder-icons", qos: .utility)
  private let cache = NSCache<NSURL, NSImage>()

  private init() { cache.countLimit = 512 }

  func load(_ url: URL) async -> NSImage {
    await withCheckedContinuation { continuation in
      queue.async { [self] in
        if let image = cache.object(forKey: url as NSURL) {
          continuation.resume(returning: image)
          return
        }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        cache.setObject(image, forKey: url as NSURL)
        continuation.resume(returning: image)
      }
    }
  }
}
