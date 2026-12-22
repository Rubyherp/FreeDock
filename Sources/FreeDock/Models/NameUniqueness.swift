import Foundation

enum NameUniqueness {
  /// The comparison key shared with the rename prompts: case- and
  /// diacritic-insensitive.
  static func normalised(_ name: String) -> String {
    name.folding(
      options: [.caseInsensitive, .diacriticInsensitive],
      locale: .current
    )
  }

  /// Returns `base` when its name is free, otherwise `base 2`, `base 3`, …
  /// With `numberedFrom`, candidates start at `base <start>`, `base <start+1>`, …
  static func unique(
    _ base: String,
    taken: [String],
    numberedFrom start: Int? = nil,
    normalisation: (String) -> String = NameUniqueness.normalised
  ) -> String {
    let used = Set(taken.map(normalisation))
    if let start {
      var number = start
      while used.contains(normalisation("\(base) \(number)")) {
        number += 1
      }
      return "\(base) \(number)"
    }
    if !used.contains(normalisation(base)) {
      return base
    }
    var number = 2
    while used.contains(normalisation("\(base) \(number)")) {
      number += 1
    }
    return "\(base) \(number)"
  }
}
