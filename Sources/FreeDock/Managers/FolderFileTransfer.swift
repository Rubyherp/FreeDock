import Foundation

enum FolderFileTransfer {
  static func destination(for item: DockItem) -> URL? {
    guard item.kind == .folder else { return nil }
    if item.smartStackSource == .downloads {
      return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
    }
    return item.smartStackSource == nil ? item.fileURL : nil
  }

  static func validate(_ sources: [URL], destination: URL) -> Bool {
    let destination = destination.resolvingSymlinksInPath().standardizedFileURL
    var directory: ObjCBool = false
    guard !sources.isEmpty,
      FileManager.default.fileExists(atPath: destination.path, isDirectory: &directory),
      directory.boolValue, FileManager.default.isWritableFile(atPath: destination.path)
    else { return false }
    var names = Set<String>()
    return sources.allSatisfy { source in
      let source = source.resolvingSymlinksInPath().standardizedFileURL
      let target = destination.appendingPathComponent(source.lastPathComponent)
      return source.isFileURL && FileManager.default.fileExists(atPath: source.path)
        && source.path != destination.path && !destination.path.hasPrefix(source.path + "/")
        && !FileManager.default.fileExists(atPath: target.path)
        && names.insert(source.lastPathComponent.lowercased()).inserted
    }
  }

  static func transfer(_ sources: [URL], destination: URL, copy: Bool) -> [String] {
    guard validate(sources, destination: destination) else {
      return [
        "The destination is unavailable, contains a file with the same name, or is inside a source folder. No files were transferred."
      ]
    }
    var errors: [String] = []
    for source in sources {
      let target = destination.appendingPathComponent(source.lastPathComponent)
      do {
        if copy {
          try FileManager.default.copyItem(at: source, to: target)
        } else {
          try FileManager.default.moveItem(at: source, to: target)
        }
      } catch { errors.append("\(source.lastPathComponent): \(error.localizedDescription)") }
    }
    return errors
  }
}
