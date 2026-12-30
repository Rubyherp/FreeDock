import Foundation

/// Checks and encoding setup shared by the JSON configuration codecs. Each
/// codec keeps its own error type and wording; this layer only decides whether
/// the input is acceptable.
enum CodecSupport {
  // Portable files embed artwork. Apply the same limit before writing and reading.
  static let maximumMiB = 16
  static let maximumByteCount = maximumMiB * 1_024 * 1_024

  /// A size problem found before decoding. Codecs map it to their own error so
  /// the message still names the file that was rejected.
  enum SizeViolation: Error, Equatable {
    case emptyFile
    case fileTooLarge
  }

  static func validateSize(_ data: Data) throws {
    guard !data.isEmpty else {
      throw SizeViolation.emptyFile
    }
    guard data.count <= maximumByteCount else {
      throw SizeViolation.fileTooLarge
    }
  }

  static func unique<T: Hashable>(_ ids: [T]) -> Bool {
    Set(ids).count == ids.count
  }

  static func encoder() -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    return encoder
  }
}
