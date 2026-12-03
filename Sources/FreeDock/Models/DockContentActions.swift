import AppKit

struct DockContentActions {
  let onItemActivation: @MainActor (DockItem, NSRect) -> Void
  let onItemTransfer:
    @MainActor (
      DockItemDragSession,
      DockItemTransferDestination,
      DockItemTransferOperation
    ) -> Bool
  let onQuickLaunchDismiss: @MainActor () -> Void
  let onAddItemsRequested: @MainActor () -> Void
  let onAddSmartStackRequested: @MainActor (SmartStackSource) -> Void
  let onFolderOptionsChanged:
    @MainActor (
      DockItem.ID,
      FolderStackOptions
    ) -> Void
  let hasRecentFiles: @MainActor () -> Bool
  let onClearRecentFilesRequested: @MainActor () -> Void
  let onOpenDocumentWithApplication:
    @MainActor (
      DockItem,
      URL
    ) -> Void
  let onOpenFilesWithApplication:
    @MainActor (
      DockItem,
      [URL]
    ) -> Bool
  let onCanOpenFilesWithApplication:
    @MainActor (
      DockItem,
      [URL]
    ) -> Bool
  let onChooseFilesForApplication: @MainActor (DockItem) -> Void
  let onCanMoveFilesToTrash: @MainActor ([URL]) -> Bool
  let onMoveFilesToTrash: @MainActor ([URL]) -> Bool
  let onEmptyTrashRequested: @MainActor () -> Void
  let onRenameItemRequested: @MainActor (DockItem) -> Void
  let onChooseCustomIconRequested: @MainActor (DockItem) -> Void
  let onRestoreOriginalIconRequested: @MainActor (DockItem) -> Void
  let onApplicationHoverChanged:
    @MainActor (
      DockItem,
      NSRect,
      Bool
    ) -> Void
  let onShowApplicationWindows:
    @MainActor (
      DockItem,
      NSRect
    ) -> Void
  let onEnableWindowThumbnails: @MainActor () -> Void
  let isWindowPreviewAccessibilityTrusted: @MainActor () -> Bool
  let isWindowPreviewScreenCaptureTrusted: @MainActor () -> Bool
  let onDismissWindowPreview: @MainActor () -> Void
}
