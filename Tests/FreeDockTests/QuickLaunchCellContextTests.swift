import Foundation
import Testing

@testable import FreeDock

/// The dock body re-runs on every pointer sample, so the Quick Launch maps are
/// folded once per pass. This pins the fold: positions follow Quick Launch's own
/// dock order (not the caller's array order), the first occurrence of an item
/// wins, and a closed dock scans nothing and matches nothing.
@MainActor
@Suite("Quick launch cell context")
struct QuickLaunchCellContextTests {
  private func result(_ label: String, dockIndex: Int) -> QuickLaunchSearchResult {
    QuickLaunchSearchResult(
      item: DockItem(kind: .application, path: "/Applications/\(label).app", label: label),
      displayLabel: label,
      dockIndex: dockIndex,
      matchKind: .exact
    )
  }

  @Test("Positions follow dock order, not the order the results arrived in")
  func positionsFollowDockOrder() {
    let third = result("Third", dockIndex: 2)
    let first = result("First", dockIndex: 0)
    let second = result("Second", dockIndex: 1)

    let context = DockContentView.QuickLaunchCellContext(results: [third, first, second])

    #expect(context.position(for: first.id) == 1)
    #expect(context.position(for: second.id) == 2)
    #expect(context.position(for: third.id) == 3)
    #expect(context.resultCount == 3)
    #expect(context.isMatching(first.id))
  }

  @Test("An item listed twice keeps its first position")
  func duplicateKeepsFirstPosition() {
    let item = DockItem(kind: .application, path: "/Applications/Dup.app", label: "Dup")
    let earlier = QuickLaunchSearchResult(
      item: item, displayLabel: "Dup", dockIndex: 0, matchKind: .exact)
    let later = QuickLaunchSearchResult(
      item: item, displayLabel: "Dup", dockIndex: 3, matchKind: .substring)

    let context = DockContentView.QuickLaunchCellContext(results: [earlier, later])

    #expect(context.position(for: item.id) == 1)
    #expect(context.resultCount == 2)
  }

  @Test("A closed Quick Launch matches nothing")
  func closedMatchesNothing() {
    let context = DockContentView.QuickLaunchCellContext.closed
    let item = DockItem(kind: .application, path: "/Applications/Anything.app", label: "Anything")

    #expect(!context.isMatching(item.id))
    #expect(context.position(for: item.id) == nil)
    #expect(context.resultCount == 0)
  }
}
