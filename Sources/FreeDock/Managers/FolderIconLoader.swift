import AppKit
import QuickLookThumbnailing

/// Immutable icon artwork returned to asynchronous folder loading tasks.
struct FolderIcon: @unchecked Sendable {
  let image: NSImage
}

/// Quick Look generates artwork asynchronously. AppKit image creation and the
/// fallback file-type icon lookup remain on the main actor.
@MainActor
final class FolderIconLoader {
  static let shared = FolderIconLoader()
  private let cache = NSCache<NSString, NSImage>()

  private init() { cache.countLimit = 512 }

  func load(_ url: URL) async -> FolderIcon {
    let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
    let key =
      "\(url.path)|\(values?.contentModificationDate?.timeIntervalSince1970 ?? 0)|\(values?.fileSize ?? 0)"
      as NSString
    if let image = cache.object(forKey: key) { return FolderIcon(image: image) }
    let request = QLThumbnailGenerator.Request(
      fileAt: url, size: CGSize(width: 96, height: 96), scale: 2, representationTypes: .all)
    let cancellation = ThumbnailCancellation(request)
    let bitmap: CGImage? = await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
          continuation.resume(returning: representation?.cgImage)
        }
      }
    } onCancel: {
      Task { @MainActor in cancellation.cancel() }
    }
    let image =
      bitmap.map { NSImage(cgImage: $0, size: NSSize(width: 96, height: 96)) }
      ?? NSWorkspace.shared.icon(forFile: url.path)
    if !Task.isCancelled { cache.setObject(image, forKey: key) }
    return FolderIcon(image: image)
  }
}

/// The older SDK's Quick Look request is not Sendable. Keep request ownership
/// and cancellation on the main actor, including when a loader task is cancelled.
@MainActor
private final class ThumbnailCancellation {
  let request: QLThumbnailGenerator.Request
  init(_ request: QLThumbnailGenerator.Request) { self.request = request }
  func cancel() { QLThumbnailGenerator.shared.cancel(request) }
}
