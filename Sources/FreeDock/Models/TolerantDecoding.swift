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
  ///
  /// The return value is deliberately ambiguous: `[]` means "no key", "wrong
  /// type" and "every entry was bad" alike. Tolerance stops at the entries, so a
  /// caller that cannot afford to lose the whole list (profiles, for one) must
  /// ask `contains(_:)` first and treat an empty result from a present key as a
  /// corrupt file rather than a clean slate.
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

extension KeyedDecodingContainer {
  /// Per-entry tolerance with a floor: distinguishes "no key", "decoded (possibly
  /// legitimately empty)" and "the key is present but unreadable". Callers that
  /// cannot afford to lose the list (docks, items, profiles) treat `.corrupt` as
  /// a corrupt file instead of a clean slate.
  enum TolerantArrayOutcome<T> {
    case absent
    case decoded([T])
    case corrupt
  }

  func tolerantArrayOutcome<T: Decodable>(
    _ type: T.Type, forKey key: Key
  ) -> TolerantArrayOutcome<T> {
    guard contains(key) else { return .absent }
    guard var container = try? nestedUnkeyedContainer(forKey: key) else { return .corrupt }
    let total = container.count ?? 0
    var values: [T] = []
    while !container.isAtEnd {
      guard let element = try? container.superDecoder() else { break }
      if let value = try? T(from: element) { values.append(value) }
    }
    if total > 0, values.isEmpty { return .corrupt }
    return .decoded(values)
  }
}
