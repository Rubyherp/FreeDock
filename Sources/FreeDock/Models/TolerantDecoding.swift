import Foundation

extension KeyedDecodingContainer {
  /// Decodes an array element by element, keeping the entries that decode and
  /// skipping the ones that do not.
  ///
  /// Config files are user-editable and hand-merged; a single malformed entry
  /// must cost that entry, not every dock and profile around it.
  ///
  /// Elements go through `superDecoder()` rather than `decode(_:)` because a
  /// failed `decode(_:)` does not advance `currentIndex`, which would retry the
  /// same element forever.
  func tolerantArray<T: Decodable>(_ type: T.Type, forKey key: Key) -> [T] {
    guard var container = try? nestedUnkeyedContainer(forKey: key) else { return [] }
    var values: [T] = []
    while !container.isAtEnd {
      guard let element = try? container.superDecoder() else { break }
      if let value = try? T(from: element) { values.append(value) }
    }
    return values
  }
}
