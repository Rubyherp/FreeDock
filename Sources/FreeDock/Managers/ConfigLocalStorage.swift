import CryptoKit
import Foundation

struct DockHistory: Codable, Sendable {
  var recentApplications: [RecentApplicationRecord]
  var recentFiles: [RecentFileRecord]
}

enum ConfigLocalStorage {
  static func historyURL(for configURL: URL) -> URL {
    configURL.deletingPathExtension().appendingPathExtension("history.json")
  }

  static func iconsURL(for configURL: URL) -> URL {
    configURL.deletingPathExtension().appendingPathExtension("icons")
  }

  static func writeHistory(_ history: DockHistory, for configURL: URL) throws {
    try FileManager.default.createDirectory(
      at: configURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(history).write(to: historyURL(for: configURL), options: .atomic)
  }

  static func externalized(_ config: AppConfig, at configURL: URL) throws -> AppConfig {
    var result = config
    result.recentFiles = []
    result.recentApplications = []
    let directory = iconsURL(for: configURL)
    for p in result.profiles.indices {
      for d in result.profiles[p].docks.indices {
        for i in result.profiles[p].docks[d].items.indices {
          guard let data = result.profiles[p].docks[d].items[i].customIconData else { continue }
          let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
          try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
          let url = directory.appendingPathComponent(hash + ".png")
          if !FileManager.default.fileExists(atPath: url.path) {
            try data.write(to: url, options: .atomic)
          }
          result.profiles[p].docks[d].items[i].customIconReference = hash
          result.profiles[p].docks[d].items[i].customIconData = nil
        }
      }
    }
    return result
  }

  static func hydrate(_ config: AppConfig, at configURL: URL) -> AppConfig {
    var result = config
    if let data = try? Data(contentsOf: historyURL(for: configURL)),
      let history = try? JSONDecoder().decode(DockHistory.self, from: data)
    {
      result.recentApplications = RecentApplicationHistoryPlanner.normalized(
        history.recentApplications)
      result.recentFiles = RecentFileHistoryPlanner.normalized(
        history.recentFiles, limit: RecentFileHistoryPlanner.maximumLimit)
    }
    for p in result.profiles.indices {
      for d in result.profiles[p].docks.indices {
        for i in result.profiles[p].docks[d].items.indices {
          guard let hash = result.profiles[p].docks[d].items[i].customIconReference,
            hash.count == 64, hash.allSatisfy({ $0.isHexDigit })
          else { continue }
          result.profiles[p].docks[d].items[i].customIconData = try? Data(
            contentsOf: iconsURL(for: configURL).appendingPathComponent(hash + ".png"))
        }
      }
    }
    return result
  }
}
