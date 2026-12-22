import Testing

@testable import FreeDock

@MainActor
@Suite("Folder stack keyboard selection")
struct FolderStackKeyboardSelectionTests {
  @Test("Folder stack selection handles grid rows, list steps, and empty folders")
  func folderStackKeyboardSelection() {
    #expect(FolderStackKeyboardSelection.destination(for: 124, from: 0, count: 0) == nil)
    #expect(FolderStackKeyboardSelection.destination(for: 123, from: 0, count: 8) == 0)
    #expect(FolderStackKeyboardSelection.destination(for: 125, from: 1, count: 8, columns: 3) == 4)
    #expect(FolderStackKeyboardSelection.destination(for: 126, from: 4, count: 8, columns: 3) == 1)
    #expect(FolderStackKeyboardSelection.destination(for: 125, from: 6, count: 8, columns: 3) == 7)
    #expect(FolderStackKeyboardSelection.destination(for: 124, from: 7, count: 8) == 7)
    #expect(
      FolderStackKeyboardSelection.destination(for: 48, modifiers: .shift, from: 2, count: 8) == 1)
    #expect(
      FolderStackKeyboardSelection.destination(for: 124, modifiers: .command, from: 2, count: 8)
        == nil)
    #expect(FolderStackKeyboardSelection.destination(for: 0, from: 2, count: 8) == nil)
  }
}
