import Foundation
import Testing

@testable import FreeDock

/// A bundle lookup that failed once must not be memoised: an app that was
/// briefly unreadable (volume not mounted, installer mid-replace, translocation
/// path change) has to recover on the next call, or its running dot and window
/// preview stay dead for the life of the process.
@MainActor
@Suite("Bundle identifier cache")
struct AppInfoCacheTests {
  private func makeBundle(at directory: URL, name: String, bundleID: String) throws -> URL {
    let bundle = directory.appendingPathComponent("\(name).app")
    let contents = bundle.appendingPathComponent("Contents")
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    let plist: [String: Any] = [
      "CFBundleIdentifier": bundleID,
      "CFBundleExecutable": name,
      "CFBundleName": name,
      "CFBundlePackageType": "APPL",
    ]
    let data = try PropertyListSerialization.data(
      fromPropertyList: plist, format: .xml, options: 0)
    try data.write(to: contents.appendingPathComponent("Info.plist"))
    try FileManager.default.createDirectory(
      at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
    try Data().write(to: contents.appendingPathComponent("MacOS/\(name)"))
    return bundle
  }

  private func scratchDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("fd-appinfo-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  @Test("A missing app does not poison the path for a later lookup")
  func failedLookupIsNotMemoised() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let path = directory.appendingPathComponent("Late.app").path

    // Nothing there yet: the failure must not be remembered as "no bundle ID".
    #expect(AppInfo.cachedBundleID(from: path) == nil)

    _ = try makeBundle(at: directory, name: "Late", bundleID: "com.example.late")

    #expect(AppInfo.cachedBundleID(from: path) == "com.example.late")
  }

  @Test("A successful lookup is still memoised")
  func successfulLookupIsMemoised() throws {
    let directory = try scratchDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bundle = try makeBundle(at: directory, name: "Stable", bundleID: "com.example.stable")
    let path = bundle.path

    #expect(AppInfo.cachedBundleID(from: path) == "com.example.stable")

    // Replace the plist behind the cache: a memoised value keeps answering from
    // memory, which is what makes the lookup cheap inside a view body.
    let contents = bundle.appendingPathComponent("Contents/Info.plist")
    let other: [String: Any] = ["CFBundleIdentifier": "com.example.changed"]
    let data = try PropertyListSerialization.data(
      fromPropertyList: other, format: .xml, options: 0)
    try data.write(to: contents)

    #expect(AppInfo.cachedBundleID(from: path) == "com.example.stable")
  }
}
