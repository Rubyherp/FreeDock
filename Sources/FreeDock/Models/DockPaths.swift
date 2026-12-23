import Foundation

/// File-system identity and well-known folder lookups shared by the model
/// planners, loaders and history.
enum DockPaths {
  /// Canonical path used to compare two URLs that may differ by symlink or
  /// relative path components.
  static func identity(of url: URL) -> String {
    url.standardizedFileURL
      .resolvingSymlinksInPath()
      .path
  }

  /// The user's Downloads folder, or a caller-provided override, standardized.
  static func downloadsURL(_ override: URL?) -> URL? {
    override?.standardizedFileURL
      ?? FileManager.default.urls(
        for: .downloadsDirectory,
        in: .userDomainMask
      ).first?.standardizedFileURL
  }
}
