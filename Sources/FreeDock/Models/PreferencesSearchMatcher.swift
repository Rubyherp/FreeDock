import Foundation

/// Folding and token matching shared by the settings catalog.
///
/// `matches` keeps its original all-tokens-substring meaning; the catalog ranks
/// by `matchCount` instead, because requiring every token meant a query like
/// "size spacing" found nothing even though both rows exist.
enum PreferencesSearchMatcher {
  static func fold(_ text: String) -> String {
    text.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: .current
    )
  }

  static func tokens(_ query: String) -> [String] {
    fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
  }

  /// How many of `tokens` appear in `text`. Zero means no match.
  static func matchCount(text: String, tokens: [String]) -> Int {
    let candidate = fold(text)
    return tokens.reduce(into: 0) { count, token in
      if candidate.contains(token) { count += 1 }
    }
  }

  static func matches(query: String, text: String) -> Bool {
    let tokens = tokens(query)
    guard !tokens.isEmpty else { return true }
    return matchCount(text: text, tokens: tokens) == tokens.count
  }
}
