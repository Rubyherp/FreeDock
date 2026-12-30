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
      return "Configurations are limited to \(ConfigFileCodec.maximumMiB) MiB. "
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
  // Portable files embed artwork. Apply the same limit before writing and reading.
  static let maximumMiB = 16
  static let maximumByteCount = maximumMiB * 1_024 * 1_024

  private struct Header: Decodable {
    let formatVersion: Int?
  }

  static func encode(_ config: AppConfig) throws -> Data {
    try encodeForStorage(config.portableForExport)
  }

  // Local saves can include history when the separate history file cannot be used.
  static func encodeForStorage(_ config: AppConfig) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let data = try encoder.encode(config)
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
    guard !data.isEmpty else {
      throw ConfigFileCodecError.emptyFile
    }
    guard data.count <= maximumByteCount else {
      throw ConfigFileCodecError.fileTooLarge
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
    guard Set(profileIDs).count == profileIDs.count else {
      throw ConfigFileCodecError.duplicateProfile
    }

    let dockIDs = config.profiles.flatMap { $0.docks.map(\.id) }
    guard Set(dockIDs).count == dockIDs.count else {
      throw ConfigFileCodecError.duplicateDock
    }
    let itemIDs = config.profiles.flatMap { $0.docks.flatMap { $0.items.map(\.id) } }
    guard Set(itemIDs).count == itemIDs.count else {
      throw ConfigFileCodecError.duplicateItem
    }
    let themeIDs = config.themes.map(\.id)
    guard Set(themeIDs).count == themeIDs.count else {
      throw ConfigFileCodecError.duplicateTheme
    }
    return config
  }
}
