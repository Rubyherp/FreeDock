import Foundation

enum ConfigFileCodecError: LocalizedError, Equatable {
  case emptyFile
  case fileTooLarge
  case unsupportedVersion(Int)
  case duplicateProfile
  case duplicateDock
  case duplicateItem
  case duplicateTheme

  var errorDescription: String? {
    switch self {
    case .emptyFile:
      return "The selected file is empty."
    case .fileTooLarge:
      return "Configurations are limited to \(CodecSupport.maximumMiB) MiB. "
        + "Try exporting individual profiles or removing custom icons."
    case .unsupportedVersion(let version):
      return
        "This configuration uses format version \(version), which this version of FreeDock cannot import."
    case .duplicateProfile:
      return "The configuration contains duplicate profile identifiers."
    case .duplicateDock:
      return "The configuration contains duplicate dock identifiers."
    case .duplicateItem:
      return "The configuration contains duplicate dock item identifiers."
    case .duplicateTheme:
      return "The configuration contains duplicate appearance theme identifiers."
    }
  }
}

enum ConfigFileCodec {
  static let maximumByteCount = CodecSupport.maximumByteCount

  private struct Header: Decodable {
    let formatVersion: Int?
  }

  static func encode(_ config: AppConfig) throws -> Data {
    try encodeForStorage(config.portableForExport)
  }

  // Local saves can include history when the separate history file cannot be used.
  static func encodeForStorage(_ config: AppConfig) throws -> Data {
    let data = try CodecSupport.encoder().encode(config)
    guard data.count <= maximumByteCount else { throw ConfigFileCodecError.fileTooLarge }
    return data
  }

  static func decodeForImport(_ data: Data, keepingHistoryOf current: AppConfig) throws -> AppConfig
  {
    // Older exports contain the sender's history. Neither replace nor clear local activity.
    var imported = try decode(data)
    imported.recentFiles = current.recentFiles
    imported.recentApplications = current.recentApplications
    return imported
  }

  static func decode(_ data: Data) throws -> AppConfig {
    do {
      try CodecSupport.validateSize(data)
    } catch let violation as CodecSupport.SizeViolation {
      throw ConfigFileCodecError(violation)
    }

    let decoder = JSONDecoder()
    let header = try decoder.decode(Header.self, from: data)
    if let version = header.formatVersion,
      version > AppConfig.currentFormatVersion
    {
      throw ConfigFileCodecError.unsupportedVersion(version)
    }

    let config = try decoder.decode(AppConfig.self, from: data)
    let profileIDs = config.profiles.map(\.id)
    guard CodecSupport.unique(profileIDs) else {
      throw ConfigFileCodecError.duplicateProfile
    }

    let dockIDs = config.profiles.flatMap { $0.docks.map(\.id) }
    guard CodecSupport.unique(dockIDs) else {
      throw ConfigFileCodecError.duplicateDock
    }
    let itemIDs = config.profiles.flatMap { $0.docks.flatMap { $0.items.map(\.id) } }
    guard CodecSupport.unique(itemIDs) else {
      throw ConfigFileCodecError.duplicateItem
    }
    let themeIDs = config.themes.map(\.id)
    guard CodecSupport.unique(themeIDs) else {
      throw ConfigFileCodecError.duplicateTheme
    }
    return config
  }
}

extension ConfigFileCodecError {
  init(_ violation: CodecSupport.SizeViolation) {
    switch violation {
    case .emptyFile:
      self = .emptyFile
    case .fileTooLarge:
      self = .fileTooLarge
    }
  }
}
