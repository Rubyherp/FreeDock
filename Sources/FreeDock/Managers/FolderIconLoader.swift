import AppKit

/// A cached folder icon, boxed so it can cross the loader's utility queue.
/// Icons produced here are fully realised bitmaps: they are never mutated or
/// resized off the main thread (callers size them with SwiftUI), which is the
/// invariant behind the unchecked conformance.
struct FolderIcon: @unchecked Sendable {
  let image: NSImage
}

/// Icon lookup and caching stay on one utility queue: the queue owns the cache,
/// and the returned box is the only value that crosses back to the main actor.
final class FolderIconLoader: @unchecked Sendable {
  static let shared = FolderIconLoader()
  private let queue = DispatchQueue(
    label: "com.freedock.folder-icons",
    qos: .utility
  )
  private let cache = NSCache<NSURL, NSImage>()

  private init() { cache.countLimit = 512 }

  func load(_ url: URL) async -> FolderIcon {
    await withCheckedContinuation { continuation in
      queue.async { [self] in
        if let image = cache.object(forKey: url as NSURL) {
          continuation.resume(returning: FolderIcon(image: image))
          return
        }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        cache.setObject(image, forKey: url as NSURL)
        continuation.resume(returning: FolderIcon(image: image))
      }
    }
  }
}
