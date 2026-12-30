import SwiftUI
import UniformTypeIdentifiers

extension DockContentView {
  /// Everything the Quick Launch chrome needs from one search pass. Built once
  /// per body pass in `quickLaunchDockLayout`, so the count, the selection label
  /// and the accessibility value cannot each re-run the fold+sort.
  struct QuickLaunchPass {
    let results: [QuickLaunchSearchResult]
    let selectedResult: QuickLaunchSearchResult?
    let selectionLabel: String
    let positionText: String?
    let accessibilityValue: String
    let isEmpty: Bool
  }

  func quickLaunchPass() -> QuickLaunchPass {
    let results = quickLaunchResults
    let selectedResult = quickLaunchSelection.selectedResult(
      in: results
    )
    let position = selectedResult.flatMap { selected in
      results.sorted { $0.dockIndex < $1.dockIndex }
        .firstIndex { $0.id == selected.id }
        .map { $0 + 1 }
    }
    let selectionLabel: String
    if let selectedResult {
      selectionLabel = selectedResult.displayLabel
    } else {
      selectionLabel =
        quickLaunchQuery.isEmpty
        ? "No launchable items"
        : "No matching items"
    }
    let queryDescription =
      quickLaunchQuery.isEmpty
      ? "All dock items"
      : "Query \(quickLaunchQuery)"
    let accessibilityValue: String
    if let selectedResult, let position {
      accessibilityValue =
        "\(queryDescription). \(selectedResult.displayLabel), selected, \(position) of \(results.count)."
    } else {
      accessibilityValue = "\(queryDescription). No matches."
    }
    return QuickLaunchPass(
      results: results,
      selectedResult: selectedResult,
      selectionLabel: selectionLabel,
      positionText: position.map { "\($0)/\(results.count)" },
      accessibilityValue: accessibilityValue,
      isEmpty: results.isEmpty
    )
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
