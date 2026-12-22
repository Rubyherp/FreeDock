import Foundation

/// Creates a unique temporary directory for one test and returns its URL. The
/// caller removes it with `defer { try? FileManager.default.removeItem(at: ...) }`.
func makeTemporaryDirectory(_ label: String) throws -> URL {
  let url = FileManager.default.temporaryDirectory
    .appendingPathComponent("fd-\(label)-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

/// Lists the quarantined copies of a corrupt `freedock.json` in `directory`.
func corruptCopies(in directory: URL) throws -> [URL] {
  try FileManager.default
    .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    .filter { $0.lastPathComponent.hasPrefix("freedock.json.corrupt-") }
}
