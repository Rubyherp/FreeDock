import Cocoa

struct AppInfo {
  let displayName: String
  let icon: NSImage

  static func resolve(from appPath: String) -> AppInfo {
    let fallbackName = (appPath as NSString)
      .lastPathComponent.replacingOccurrences(of: ".app", with: "")
    let fallbackIcon = NSWorkspace.shared.icon(forFile: appPath)
    fallbackIcon.size = NSSize(width: 48, height: 48)

    guard FileManager.default.fileExists(atPath: appPath),
      let bundle = Bundle(path: appPath)
    else {
      return AppInfo(displayName: fallbackName, icon: fallbackIcon)
    }

    let name =
      bundle.localizedInfoDictionary?["CFBundleDisplayName"] as? String
      ?? bundle.infoDictionary?["CFBundleDisplayName"] as? String
      ?? bundle.infoDictionary?["CFBundleName"] as? String
      ?? fallbackName

    let icon = NSWorkspace.shared.icon(forFile: appPath)
    icon.size = NSSize(width: 48, height: 48)
    return AppInfo(displayName: name, icon: icon)
  }

  static func resolveBundleID(from appPath: String) -> String? {
    guard FileManager.default.fileExists(atPath: appPath),
      let bundle = Bundle(path: appPath)
    else { return nil }
    return bundle.bundleIdentifier
  }

  /// Bundle identifiers are read from the app's `Info.plist`, which is far too
  /// slow to repeat from a view body. Only *successful* resolutions are
  /// memoized: a path whose bundle cannot be read right now (unmounted volume,
  /// app mid-replace, translocation path change) must be retried on the next
  /// call, because a negative result is a statement about this instant, not
  /// about the item. A bundle identity change means a reinstall, which the dock
  /// sees as a new path entry anyway.
  @MainActor private static var bundleIDCache: [String: String] = [:]

  @MainActor
  static func cachedBundleID(from appPath: String) -> String? {
    if let cached = bundleIDCache[appPath], !cached.isEmpty {
      return cached
    }
    guard let resolved = resolveBundleID(from: appPath), !resolved.isEmpty else {
      // Drop any stale entry (including the old empty-string sentinel) so the
      // next call goes back to the bundle on disk.
      bundleIDCache[appPath] = nil
      return nil
    }
    if bundleIDCache.count >= 512 {
      bundleIDCache.removeAll(keepingCapacity: true)
    }
    bundleIDCache[appPath] = resolved
    return resolved
  }

  /// The Hermes app ships a setup build under a second bundle identifier. Both
  /// ids resolve to the same running application, so matching on either one is
  /// deliberate; nothing else in AppInfo special-cases a product.
  static func launchTargetBundleID(from bundleID: String) -> String {
    bundleID == "com.nousresearch.hermes.setup"
      ? "com.nousresearch.hermes" : bundleID
  }
}

extension DockItem {
  /// Bundle identifier for application items, memoized so render passes never
  /// touch the app bundle on disk.
  @MainActor var resolvedBundleID: String? {
    guard kind == .application,
      let bundleID = AppInfo.cachedBundleID(from: path)
    else { return nil }
    return AppInfo.launchTargetBundleID(from: bundleID)
  }
}
