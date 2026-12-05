import SwiftUI
import UniformTypeIdentifiers

extension DockContentView {
  func quickLaunchResultPosition(
    for itemID: DockItem.ID
  ) -> Int? {
    quickLaunchResultsInDockOrder.firstIndex {
      $0.id == itemID
    }.map { $0 + 1 }
  }

  var quickLaunchAccessibilityValue: String {
    let queryDescription =
      quickLaunchQuery.isEmpty
      ? "All dock items"
      : "Query \(quickLaunchQuery)"
    guard
      let selectedResult = quickLaunchSelection.selectedResult(
        in: quickLaunchResults
      ), let position = quickLaunchResultPosition(for: selectedResult.id)
    else {
      return "\(queryDescription). No matches."
    }
    return
      "\(queryDescription). \(selectedResult.displayLabel), selected, \(position) of \(quickLaunchResults.count)."
  }

  func resetQuickLaunch() {
    quickLaunchQuery = ""
    hoveredItem = nil
    var selection = QuickLaunchSelection()
    selection.reconcile(
      with: QuickLaunchSearch.results(
        in: presentedItems,
        matching: ""
      ))
    quickLaunchSelection = selection
  }

  func reconcileQuickLaunchSelection() {
    guard state.isQuickLaunchPresented else { return }
    var selection = quickLaunchSelection
    selection.reconcile(with: quickLaunchResults)
    quickLaunchSelection = selection
  }

  func updateQuickLaunchSelectionFromHover(
    _ itemID: DockItem.ID?
  ) {
    guard state.isQuickLaunchPresented,
      let itemID,
      matchingItemIDs.contains(itemID)
    else {
      return
    }
    quickLaunchSelection = QuickLaunchSelection(
      selectedItemID: itemID
    )
  }

  func handleQuickLaunchCommand(
    _ command: QuickLaunchSearchField.Command
  ) {
    guard state.isQuickLaunchPresented else { return }

    switch command {
    case .moveLeft, .moveUp, .previous:
      moveQuickLaunchSelection(.previous)
    case .moveRight, .moveDown, .next:
      moveQuickLaunchSelection(.next)
    case .activate:
      activateQuickLaunchSelection()
    case .dismiss:
      actions.onQuickLaunchDismiss()
    }
  }

  func moveQuickLaunchSelection(
    _ direction: QuickLaunchNavigationDirection
  ) {
    var selection = quickLaunchSelection
    selection.move(direction, in: quickLaunchResultsInDockOrder)
    quickLaunchSelection = selection
  }

  func activateQuickLaunchSelection() {
    guard
      let result = quickLaunchSelection.selectedResult(
        in: quickLaunchResults
      )
    else {
      NSSound.beep()
      return
    }
    actions.onItemActivation(
      result.item,
      .zero
    )
  }

}
