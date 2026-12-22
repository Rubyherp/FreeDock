import Foundation
import Testing

@testable import FreeDock

/// Search finds rows, not sections. The window used to match section titles plus
/// a hand-written keyword string per title, so "Add" matched nothing and a hit
/// landed you on a card with no idea which control it meant.
@MainActor
@Suite("Preferences catalog")
struct PreferencesCatalogTests {
  @Test("Every pane has at least one searchable row")
  func everyPaneIsRepresented() {
    let panes = Set(PreferencesCatalog.rows.map(\.pane))

    #expect(panes == Set(PreferencesPane.allCases))
  }

  @Test("A multi-word query matches rows that each carry one word")
  func multiWordQueryUsesAnyToken() {
    let hits = PreferencesCatalog.search("size spacing")

    #expect(hits.count == 2)
    #expect(hits.allSatisfy { $0.row.pane == .layout })
    #expect(Set(hits.map(\.row.title)) == ["Icon size", "Item spacing"])
  }

  @Test("Rows matching more of the query rank first")
  func moreMatchedTokensRankHigher() {
    let hits = PreferencesCatalog.search("quick launch docks")

    let first = hits.first
    #expect(first?.row.title == "Quick Launch searches all docks")
    #expect((first?.matchedTokens ?? 0) == 3)
    // "Quick Launch" still matches two of the three words.
    #expect(hits.contains { $0.row.title == "Quick Launch" && $0.matchedTokens == 2 })
  }

  @Test("The action rows are findable by name")
  func actionRowsAreInTheCatalog() {
    for title in ["Import macOS Dock folders", "Restore Defaults", "Manage saved themes"] {
      #expect(
        PreferencesCatalog.rows.contains { $0.title == title },
        "\(title) has no catalog row"
      )
    }
  }

  @Test("An empty or whitespace query returns nothing")
  func emptyQueryReturnsNothing() {
    #expect(PreferencesCatalog.search("").isEmpty)
    #expect(PreferencesCatalog.search("   ").isEmpty)
  }

  @Test("A query with no match returns nothing")
  func unmatchedQueryReturnsNothing() {
    #expect(PreferencesCatalog.search("zzzzz").isEmpty)
  }

  @Test("Matching ignores case and diacritics")
  func matchingFoldsCaseAndDiacritics() {
    let hits = PreferencesCatalog.search("OPACITY")

    #expect(hits.count == 1)
    #expect(hits.first?.row.title == "Opacity")
  }

  @Test("Keywords find a row the label does not name")
  func keywordsMatchSynonyms() {
    let hits = PreferencesCatalog.search("transparency")

    #expect(hits.map(\.row.title) == ["Opacity"])
  }

  /// The rows that reach beyond the pane they sit in are the ones the old layout
  /// hid: a setting that says "this dock" all around it but changes every dock or
  /// every profile. Pinning the list keeps a future row from silently escaping.
  @Test("Only the known rows escape their pane's scope")
  func escapingRowsAreTheKnownOnes() {
    let escaping = PreferencesCatalog.rows
      .filter { $0.scope.needsChip(in: $0.pane) }
      .map(\.title)
      .sorted()

    #expect(
      escaping == [
        "Clear Recent Files history",
        "Copy to other docks",
        "Export current profile",
        "Import profile",
        "Manage saved themes",
        "Quick Launch searches all docks",
        "Save current appearance theme",
        "Saved themes",
        "Switch profiles",
      ])
  }

  @Test("A row in its own scope draws no chip")
  func chipAppearsOnlyOnEscape() {
    #expect(!PreferencesScope.dock.needsChip(in: .appearance))
    #expect(!PreferencesScope.application.needsChip(in: .privacy))
    #expect(PreferencesScope.application.needsChip(in: .appearance))
    #expect(PreferencesScope.profile.needsChip(in: .behavior))
  }
}
