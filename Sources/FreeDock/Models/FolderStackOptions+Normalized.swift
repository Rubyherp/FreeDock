import Foundation

extension FolderStackOptions {
  /// The options a stack actually runs with, once the item's smart-stack
  /// defaults are applied: Recent Files never shows hidden files, and
  /// "recently opened" sorting only exists for Recent Files.
  static func normalized(for item: DockItem) -> FolderStackOptions {
    var options =
      item.folderOptions
      ?? item.smartStackSource?.defaultOptions
      ?? FolderStackOptions()
    if item.smartStackSource == .recentFiles {
      options.showHiddenFiles = false
    } else if options.sortOrder == .recentlyOpened {
      options.sortOrder =
        item.smartStackSource?.defaultOptions.sortOrder
        ?? .name
    }
    return options
  }
}
