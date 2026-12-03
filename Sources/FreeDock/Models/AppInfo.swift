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
  /// slow to repeat from a view body. Results are memoized per path; a bundle
  /// identity change means a reinstall, which the dock sees as a new path entry
  /// anyway.
  @MainActor private static var bundleIDCache: [String: String] = [:]

  @MainActor
  static func cachedBundleID(from appPath: String) -> String? {
    if let cached = bundleIDCache[appPath] {
      return cached.isEmpty ? nil : cached
    }
    if bundleIDCache.count > 512 {
      bundleIDCache.removeAll(keepingCapacity: true)
    }
    let resolved = resolveBundleID(from: appPath) ?? ""
    bundleIDCache[appPath] = resolved
    return resolved.isEmpty ? nil : resolved
  }

  /// Hermes installs a setup launcher that opens a separately bundled runtime.
  /// Keep this alias explicit: a `.setup` suffix alone does not establish that
  /// another application is the launch target.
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
