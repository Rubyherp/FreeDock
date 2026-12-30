import Foundation

/// Pure state for coordinating nested Finder drop targets in a dock.
///
/// An application cell sits inside the dock's parent pin target. App targeting
/// and claimed app drops suppress that parent so one Finder payload cannot be
/// handled twice. A claim's suppression lasts only through the current nested
/// drop-dispatch turn and is independent of asynchronous provider loading.
struct DockExternalFileDropClaimState: Equatable, Sendable {
  private(set) var applicationTargetItemID: UUID?
  private(set) var activeOperationID: UUID?
  private(set) var dispatchSuppressionOperationID: UUID?

  init() {}

  var isOperationInProgress: Bool {
    activeOperationID != nil
  }

  var isAwaitingDispatchRelease: Bool {
    dispatchSuppressionOperationID != nil
  }

  var shouldSuppressParentPinDrop: Bool {
    applicationTargetItemID != nil
      || dispatchSuppressionOperationID != nil
  }

  mutating func applicationTargetEntered(itemID: UUID) {
    applicationTargetItemID = itemID
  }

  mutating func applicationTargetExited(itemID: UUID) {
    guard applicationTargetItemID == itemID else { return }
    applicationTargetItemID = nil
  }

  /// Starts an ordinary parent-target load without claiming it for an app.
  @discardableResult
  mutating func beginOperation(
    operationID: UUID = UUID()
  ) -> UUID {
    activeOperationID = operationID
    return operationID
  }

  /// Claims a Finder payload for one app and starts its asynchronous load.
  @discardableResult
  mutating func claimApplicationDrop(
    itemID: UUID,
    operationID: UUID = UUID()
  ) -> UUID {
    applicationTargetItemID = itemID
    activeOperationID = operationID
    dispatchSuppressionOperationID = operationID
    return operationID
  }

  /// Finishes only the current operation.
  @discardableResult
  mutating func finishOperation(_ operationID: UUID) -> Bool {
    guard activeOperationID == operationID else {
      return false
    }

    activeOperationID = nil
    return true
  }

  /// Releases a claim on the next dispatch turn, without ending its load.
  @discardableResult
  mutating func releaseDispatchSuppression(
    for operationID: UUID
  ) -> Bool {
    guard dispatchSuppressionOperationID == operationID else {
      return false
    }
    dispatchSuppressionOperationID = nil
    return true
  }

  mutating func reset() {
    applicationTargetItemID = nil
    activeOperationID = nil
    dispatchSuppressionOperationID = nil
  }
}
