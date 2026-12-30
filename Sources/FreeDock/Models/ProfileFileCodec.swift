import Foundation

struct DockProfileArchive: Codable, Equatable, Sendable {
  static let currentFormatVersion = 1

  var formatVersion: Int
  var profile: DockProfile
  var shortcut: GlobalShortcut?

  init(profile: DockProfile, shortcut: GlobalShortcut?) {
    formatVersion = Self.currentFormatVersion
    self.profile = profile
    self.shortcut = shortcut
  }

  func materializedProfile(named name: String) -> DockProfile {
    DockProfile(
      name: name,
      docks: profile.docks.map {
        $0.duplicated(name: $0.name, position: $0.position)
      },
      automationRules: profile.automationRules.map {
        ProfileAutomationRule(
          triggerKind: $0.triggerKind,
          value: $0.value,
          label: $0.label,
          isEnabled: $0.isEnabled
        )
      }
    )
  }
}

enum ProfileFileCodecError: LocalizedError, Equatable {
  case emptyFile
  case fileTooLarge
  case unsupportedVersion(Int)
  case duplicateDock
  case duplicateItem

  var errorDescription: String? {
    switch self {
    case .emptyFile:
      return "The selected profile file is empty."
    case .fileTooLarge:
      return "Profiles are limited to \(CodecSupport.maximumMiB) MiB. "
        + "Try removing custom icons before exporting."
    case .unsupportedVersion(let version):
      return "This profile uses unsupported format version \(version)."
    case .duplicateDock:
      return "The profile contains duplicate dock identifiers."
    case .duplicateItem:
      return "The profile contains duplicate dock-item identifiers."
    }
  }
}

enum ProfileFileCodec {
  static let maximumByteCount = CodecSupport.maximumByteCount

  static func encode(_ archive: DockProfileArchive) throws -> Data {
    let data = try CodecSupport.encoder().encode(archive)
    guard data.count <= maximumByteCount else { throw ProfileFileCodecError.fileTooLarge }
    return data
  }

  static func decode(_ data: Data) throws -> DockProfileArchive {
    do {
      try CodecSupport.validateSize(data)
    } catch let violation as CodecSupport.SizeViolation {
      throw ProfileFileCodecError(violation)
    }
    let archive = try JSONDecoder().decode(DockProfileArchive.self, from: data)
    guard archive.formatVersion <= DockProfileArchive.currentFormatVersion else {
      throw ProfileFileCodecError.unsupportedVersion(archive.formatVersion)
    }
    let dockIDs = archive.profile.docks.map(\.id)
    guard CodecSupport.unique(dockIDs) else {
      throw ProfileFileCodecError.duplicateDock
    }
    let itemIDs = archive.profile.docks.flatMap { $0.items.map(\.id) }
    guard CodecSupport.unique(itemIDs) else {
      throw ProfileFileCodecError.duplicateItem
    }
    return archive
  }
}

extension ProfileFileCodecError {
  init(_ violation: CodecSupport.SizeViolation) {
    switch violation {
    case .emptyFile:
      self = .emptyFile
    case .fileTooLarge:
      self = .fileTooLarge
    }
  }
}
