import SwiftUI
import UniformTypeIdentifiers

/// Icons retain precise reorder/app-open targets; the rest of the shelf,
/// including its padding, is an append target for either kind of drag.
@MainActor
struct DockShelfDropDelegate: DropDelegate {
  let isEnabled: Bool
  @Binding var isTargeted: Bool
  let itemDelegate: DockItemDropDelegate
  let onFileDrop: @MainActor ([NSItemProvider]) -> Bool

  func validateDrop(info: DropInfo) -> Bool {
    guard isEnabled else { return false }
    if info.hasItemsConforming(to: [.freeDockItem]) {
      return itemDelegate.validateDrop(info: info)
    }
    return info.hasItemsConforming(to: [.fileURL])
  }

  func dropEntered(info: DropInfo) { isTargeted = validateDrop(info: info) }
  func dropExited(info: DropInfo) { isTargeted = false }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    guard validateDrop(info: info) else { return DropProposal(operation: .forbidden) }
    if info.hasItemsConforming(to: [.freeDockItem]) {
      return itemDelegate.dropUpdated(info: info)
    }
    return DropProposal(operation: .copy)
  }

  func performDrop(info: DropInfo) -> Bool {
    defer { isTargeted = false }
    guard validateDrop(info: info) else { return false }
    if info.hasItemsConforming(to: [.freeDockItem]) {
      return itemDelegate.performDrop(info: info)
    }
    return onFileDrop(info.itemProviders(for: [.fileURL]))
  }
}
