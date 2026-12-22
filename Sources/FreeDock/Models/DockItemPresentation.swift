import Cocoa

/// Presentations are cheap to rebuild but reading icons and names is not, so a
/// short lifetime keeps availability fresh without re-reading on every pass.
private let presentationCacheLifetime: TimeInterval = 2

@MainActor
struct DockItemPresentation {
  let displayName: String
  let icon: NSImage
  let bundleID: String?
  let isAvailable: Bool
  let kindDescription: String
  let badgeSymbolName: String?

  /// Everything that changes the rendered presentation. Hashing this costs a
  /// fraction of what the old JSON-encoded cache key cost, and it allocates
  /// nothing like a base64 string of the item's icon data.
  struct Key: Hashable {
    let item: DockItem
    let trashIsEmpty: Bool

    static func == (lhs: Key, rhs: Key) -> Bool {
      lhs.trashIsEmpty == rhs.trashIsEmpty
        && lhs.item.kind == rhs.item.kind
        && lhs.item.path == rhs.item.path
        && lhs.item.label == rhs.item.label
        && lhs.item.folderOptions == rhs.item.folderOptions
        && lhs.item.smartStackSource == rhs.item.smartStackSource
        && lhs.item.customIconData == rhs.item.customIconData
    }

    /// Identity is deliberately excluded: two items that render identically
    /// should share a cached presentation even if one was re-created.
    func hash(into hasher: inout Hasher) {
      hasher.combine(item.kind)
      hasher.combine(item.path)
      hasher.combine(item.label)
      hasher.combine(item.folderOptions)
      hasher.combine(item.smartStackSource)
      hasher.combine(item.customIconData)
      hasher.combine(trashIsEmpty)
    }
  }

  static func key(for item: DockItem) -> Key {
    Key(
      item: item,
      trashIsEmpty: item.kind == .trash && TrashMonitor.shared.isEmpty
    )
  }

  /// The first body pass runs before `refreshPresentation()` lands. Building the
  /// placeholder must not touch the filesystem, which is what keeps the cell
  /// from resolving inside its body.
  static func placeholder(for item: DockItem) -> DockItemPresentation {
    let name =
      item.label
      ?? (item.path.isEmpty ? "" : URL(fileURLWithPath: item.path).lastPathComponent)
    return DockItemPresentation(
      displayName: name,
      icon: NSImage(named: NSImage.applicationIconName) ?? NSImage(),
      bundleID: nil,
      isAvailable: true,
      kindDescription: "",
      badgeSymbolName: nil
    )
  }

  /// `NSCache` needs object keys; wrap the value key with a precomputed hash so
  /// bucket lookups do not rehash the item's icon data.
  private final class CacheKey: NSObject {
    let key: Key
    private let hashedValue: Int

    init(_ key: Key) {
      self.key = key
      hashedValue = key.hashValue
      super.init()
    }

    override var hash: Int { hashedValue }

    override func isEqual(_ object: Any?) -> Bool {
      (object as? CacheKey)?.key == key
    }
  }

  private final class Cached: NSObject {
    let value: DockItemPresentation
    let expiresAt: Date

    init(_ value: DockItemPresentation) {
      self.value = value
      expiresAt = Date().addingTimeInterval(presentationCacheLifetime)
    }
  }

  private static let cache: NSCache<CacheKey, Cached> = {
    let cache = NSCache<CacheKey, Cached>()
    cache.countLimit = 512
    return cache
  }()

  #if DEBUG
    /// Test seam: number of cache misses, so the caching behaviour can be
    /// asserted without timing anything.
    private(set) static var uncachedResolveCount = 0
  #endif

  static func resolve(_ item: DockItem) -> DockItemPresentation {
    let cacheKey = CacheKey(key(for: item))
    if let cached = cache.object(forKey: cacheKey), cached.expiresAt > Date() {
      return cached.value
    }
    let value = resolveUncached(item)
    cache.setObject(Cached(value), forKey: cacheKey)
    return value
  }

  /// Drops every cached presentation, for callers that know the dock content
  /// changed in a way the key cannot see.
  static func invalidateCache() {
    cache.removeAllObjects()
  }

  private static func resolveUncached(_ item: DockItem) -> DockItemPresentation {
    #if DEBUG
      uncachedResolveCount += 1
    #endif
    if item.kind == .trash {
      let isEmpty = TrashMonitor.shared.isEmpty
      let image =
        NSImage(
          named: isEmpty
            ? NSImage.trashEmptyName
            : NSImage.trashFullName
        )
        ?? systemIcon(
          preferredName: "trash.fill",
          fallbackName: "trash",
          accessibilityDescription: "Trash"
        )
      image.size = NSSize(width: 64, height: 64)
      return DockItemPresentation(
        displayName: item.label.flatMap(\.nonEmpty) ?? "Trash",
        icon: image,
        bundleID: nil,
        isAvailable: TrashController.trashURL != nil,
        kindDescription: isEmpty ? "empty trash" : "trash containing items",
        badgeSymbolName: nil
      )
    }
    if let source = item.smartStackSource {
      return resolveSmartStack(item, source: source)
    }

    let path = item.path
    let isAvailable =
      !path.isEmpty
      && FileManager.default.fileExists(atPath: path)
    let fallbackName = URL(fileURLWithPath: path).lastPathComponent
    let resolvedName =
      item.label.flatMap(\.nonEmpty)
      ?? (path.isEmpty
      ? item.kind.displayName
      : FileManager.default.displayName(atPath: path))
      .nonEmpty
      ?? fallbackName
      .nonEmpty
      ?? item.kind.displayName
    let displayName =
      item.kind == .application
      ? (resolvedName as NSString).deletingPathExtension
      : resolvedName

    let icon: NSImage
    if let customIcon = customIcon(for: item) {
      icon = customIcon
    } else if isAvailable {
      icon =
        (NSWorkspace.shared.icon(forFile: path).copy() as? NSImage)
        ?? NSWorkspace.shared.icon(forFile: path)
    } else {
      icon =
        NSImage(
          systemSymbolName: item.kind.fallbackSymbolName,
          accessibilityDescription: displayName
        ) ?? NSImage()
    }
    icon.size = NSSize(width: 64, height: 64)

    let bundleID = item.resolvedBundleID
    return DockItemPresentation(
      displayName: displayName,
      icon: icon,
      bundleID: bundleID,
      isAvailable: isAvailable,
      kindDescription: item.kind.displayName.lowercased(),
      badgeSymbolName: item.kind == .folder
        ? "square.grid.2x2.fill"
        : nil
    )
  }

  private static func resolveSmartStack(
    _ item: DockItem,
    source: SmartStackSource
  ) -> DockItemPresentation {
    let displayName =
      item.label.flatMap(\.nonEmpty)
      ?? source.defaultLabel

    switch source {
    case .recentFiles:
      let icon =
        customIcon(for: item)
        ?? systemIcon(
          preferredName: "clock.fill",
          fallbackName: "clock",
          accessibilityDescription: displayName
        )
      icon.size = NSSize(width: 64, height: 64)
      return DockItemPresentation(
        displayName: displayName,
        icon: icon,
        bundleID: nil,
        isAvailable: true,
        kindDescription: "recent files stack",
        badgeSymbolName: "clock.fill"
      )

    case .downloads:
      let downloadsURL = FileManager.default.urls(
        for: .downloadsDirectory,
        in: .userDomainMask
      ).first?.standardizedFileURL
      let isAvailable =
        downloadsURL.map {
          FileManager.default.fileExists(atPath: $0.path)
        } ?? false
      let icon: NSImage
      if let customIcon = customIcon(for: item) {
        icon = customIcon
      } else if let downloadsURL, isAvailable {
        let workspaceIcon = NSWorkspace.shared.icon(
          forFile: downloadsURL.path
        )
        icon =
          (workspaceIcon.copy() as? NSImage)
          ?? workspaceIcon
      } else {
        icon = systemIcon(
          preferredName: "arrow.down.circle.fill",
          fallbackName: "folder",
          accessibilityDescription: displayName
        )
      }
      icon.size = NSSize(width: 64, height: 64)
      return DockItemPresentation(
        displayName: displayName,
        icon: icon,
        bundleID: nil,
        isAvailable: isAvailable,
        kindDescription: "downloads stack",
        badgeSymbolName: "arrow.down"
      )
    }
  }

  private static func systemIcon(
    preferredName: String,
    fallbackName: String,
    accessibilityDescription: String
  ) -> NSImage {
    NSImage(
      systemSymbolName: preferredName,
      accessibilityDescription: accessibilityDescription
    )
      ?? NSImage(
        systemSymbolName: fallbackName,
        accessibilityDescription: accessibilityDescription
      )
      ?? NSImage()
  }

  private static func customIcon(for item: DockItem) -> NSImage? {
    guard let data = item.customIconData,
      let image = NSImage(data: data)
    else { return nil }
    return (image.copy() as? NSImage) ?? image
  }
}

extension String {
  fileprivate var nonEmpty: String? {
    trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
  }
}

extension DockItemKind {
  var displayName: String {
    switch self {
    case .application: return "Application"
    case .document: return "Document"
    case .folder: return "Folder"
    case .separator: return "Separator"
    case .trash: return "Trash"
    }
  }

  var fallbackSymbolName: String {
    switch self {
    case .application: return "app"
    case .document: return "doc"
    case .folder: return "folder"
    case .separator: return "minus"
    case .trash: return "trash"
    }
  }
}
