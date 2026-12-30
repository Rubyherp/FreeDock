import Foundation
import Testing

@testable import FreeDock

@MainActor
@Suite("Dock item model")
struct DockItemModelTests {
  @Test("Legacy dock items decode as typed applications and separators")
  func dockItemLegacyMigration() throws {
    let appID = UUID()
    let appData = Data(
      """
      {
        "id": "\(appID.uuidString)",
        "appPath": "/Applications/Safari.app",
        "label": "Safari",
        "isSeparator": false
      }
      """.utf8)
    let app = try JSONDecoder().decode(DockItem.self, from: appData)

    #expect(app.id == appID)
    #expect(app.kind == .application)
    #expect(app.path == "/Applications/Safari.app")
    #expect(app.appPath == app.path)
    #expect(!app.isSeparator)
    #expect(app.folderOptions == nil)

    let separatorData = Data(
      """
      {
        "id": "\(UUID().uuidString)",
        "appPath": "/a/legacy/value/that/must/be/ignored",
        "isSeparator": true
      }
      """.utf8)
    let separator = try JSONDecoder().decode(DockItem.self, from: separatorData)

    #expect(separator.kind == .separator)
    #expect(separator.path.isEmpty)
    #expect(separator.isSeparator)
  }

  @Test("Typed dock items round-trip without duplicate path keys")
  func typedDockItemsRoundTrip() throws {
    let options = FolderStackOptions(
      presentation: .list,
      sortOrder: .dateModified,
      showHiddenFiles: true
    )
    let items = [
      DockItem(
        kind: .application,
        path: "/Applications/FreeDock.app",
        label: "FreeDock",
        customIconData: Data([0, 1, 2, 3])
      ),
      DockItem(
        kind: .document,
        path: "/Users/test/Notes.txt",
        label: "Notes"
      ),
      DockItem(
        kind: .folder,
        path: "/Users/test/Downloads",
        label: "Downloads",
        folderOptions: options
      ),
      DockItem.separator(),
    ]

    let data = try JSONEncoder().encode(items)
    let decoded = try JSONDecoder().decode([DockItem].self, from: data)
    let objects = try #require(
      JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    )

    #expect(decoded == items)
    let folder = try #require(decoded.dropFirst(2).first)
    let folderObject = try #require(objects.dropFirst(2).first)
    let firstItem = try #require(decoded.first)
    let firstObject = try #require(objects.first)
    #expect(folder.folderOptions == options)
    #expect(objects.allSatisfy { $0["path"] != nil })
    // The legacy key is written alongside `path` on purpose: a build that predates
    // `path` reads only `appPath`, and a downgrade must still find the item.
    #expect(objects.allSatisfy { $0["appPath"] as? String == $0["path"] as? String })
    #expect(objects.allSatisfy { $0["isSeparator"] != nil })
    #expect(folderObject["kind"] as? String == "folder")
    #expect(firstItem.customIconData == Data([0, 1, 2, 3]))
    #expect(firstObject["customIconData"] != nil)
  }

  @Test("Unknown item and folder option values migrate tolerantly")
  func dockItemUnknownValueFallbacks() throws {
    let unknownKindData = Data(
      """
      {
        "id": "\(UUID().uuidString)",
        "path": "/tmp/example",
        "appPath": "/tmp/stale",
        "kind": "future-smart-stack",
        "isSeparator": false
      }
      """.utf8)
    let unknownKind = try JSONDecoder().decode(
      DockItem.self,
      from: unknownKindData
    )

    #expect(unknownKind.kind == .application)
    #expect(unknownKind.path == "/tmp/example")

    let folderData = Data(
      """
      {
        "id": "\(UUID().uuidString)",
        "path": "/tmp/folder",
        "kind": "folder",
        "isSeparator": false,
        "folderOptions": {
          "presentation": "future-carousel",
          "sortOrder": "future-relevance",
          "showHiddenFiles": "not-a-boolean"
        }
      }
      """.utf8)
    let folder = try JSONDecoder().decode(DockItem.self, from: folderData)

    #expect(folder.kind == .folder)
    #expect(folder.folderOptions == FolderStackOptions())
  }

  @Test("Pinning URLs classifies applications, folders, and documents")
  func dockItemURLClassification() throws {
    let temporaryDirectory = try makeDockItemTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

    let applicationURL = temporaryDirectory.appendingPathComponent("Example.app")
    let folderURL = temporaryDirectory.appendingPathComponent("Projects")
    let documentURL = temporaryDirectory.appendingPathComponent("Notes.txt")
    try FileManager.default.createDirectory(
      at: applicationURL,
      withIntermediateDirectories: true
    )
    try FileManager.default.createDirectory(
      at: folderURL,
      withIntermediateDirectories: true
    )
    try Data("notes".utf8).write(to: documentURL)

    let application = try #require(DockItem.pinnedItem(at: applicationURL))
    let folder = try #require(DockItem.pinnedItem(at: folderURL))
    let document = try #require(DockItem.pinnedItem(at: documentURL))

    #expect(application.kind == .application)
    #expect(application.label == "Example")
    #expect(folder.kind == .folder)
    #expect(folder.folderOptions == FolderStackOptions())
    #expect(document.kind == .document)
    #expect(
      DockItem.pinnedItem(
        at: temporaryDirectory.appendingPathComponent("Missing")
      ) == nil
    )
    #expect(DockItem.pinnedItem(at: URL(string: "https://example.com")!) == nil)
  }

  @Test("Dock duplication preserves typed item metadata with fresh IDs")
  func typedDockItemDuplication() {
    let options = FolderStackOptions(
      presentation: .grid,
      sortOrder: .kind,
      showHiddenFiles: true
    )
    let original = DockConfig(
      name: "Files",
      items: [
        DockItem(
          kind: .document,
          path: "/tmp/Brief.pdf",
          label: "Brief",
          customIconData: Data([4, 5, 6])
        ),
        DockItem(
          kind: .folder,
          path: "/tmp/Project",
          label: "Project",
          folderOptions: options
        ),
        .separator(),
      ]
    )

    let duplicate = original.duplicated(name: "Files Copy", position: .zero)

    #expect(duplicate.items.map(\.id) != original.items.map(\.id))
    #expect(duplicate.items.map(\.kind) == original.items.map(\.kind))
    #expect(duplicate.items.map(\.path) == original.items.map(\.path))
    #expect(duplicate.items.map(\.label) == original.items.map(\.label))
    #expect(
      duplicate.items.map(\.customIconData)
        == original.items.map(\.customIconData)
    )
    #expect(
      duplicate.items.map(\.folderOptions)
        == original.items.map(\.folderOptions)
    )
  }

  @Test("Dock item planner preserves URL order and skips repeated identities")
  func dockItemPlannerOrderAndUniqueness() throws {
    let temporaryDirectory = try makeDockItemTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

    let firstURL = temporaryDirectory.appendingPathComponent("First.txt")
    let secondURL = temporaryDirectory.appendingPathComponent("Second.txt")
    let folderURL = temporaryDirectory.appendingPathComponent("Folder")
    let firstAliasURL = temporaryDirectory.appendingPathComponent("First Alias.txt")
    let missingURL = temporaryDirectory.appendingPathComponent("Missing.txt")
    try Data("first".utf8).write(to: firstURL)
    try Data("second".utf8).write(to: secondURL)
    try FileManager.default.createDirectory(
      at: folderURL,
      withIntermediateDirectories: true
    )
    try FileManager.default.createSymbolicLink(
      at: firstAliasURL,
      withDestinationURL: firstURL
    )

    let existing = [
      try #require(DockItem.pinnedItem(at: firstURL)),
      DockItem.separator(),
    ]
    let plan = DockItemPlanner.planAdding(
      urls: [
        secondURL,
        folderURL,
        secondURL,
        firstAliasURL,
        missingURL,
      ],
      to: existing
    )

    #expect(plan.addedCount == 2)
    #expect(plan.skippedCount == 3)
    #expect(plan.items.count == existing.count + 2)
    #expect(
      plan.items.suffix(2).map(\.path) == [
        secondURL.standardizedFileURL.path,
        folderURL.standardizedFileURL.path,
      ])
    #expect(plan.items.suffix(2).map(\.kind) == [.document, .folder])
  }

  @Test("Trash items round-trip without a filesystem path")
  func trashItemRoundTrip() throws {
    let item = DockItem.trash()
    let data = try JSONEncoder().encode(item)
    let decoded = try JSONDecoder().decode(DockItem.self, from: data)

    #expect(decoded == item)
    #expect(decoded.kind == .trash)
    #expect(decoded.path.isEmpty)
    #expect(decoded.fileURL == nil)
    #expect(decoded.label == "Trash")
  }

  @Test("Dock item planner allows one Trash item per dock")
  func dockItemPlannerTrashUniqueness() throws {
    let existing = [DockItem.separator()]
    let added = DockItemPlanner.planAddingTrash(to: existing)
    let trash = try #require(added.items.last)

    #expect(added.addedCount == 1)
    #expect(added.skippedCount == 0)
    #expect(trash.kind == .trash)

    let duplicate = DockItemPlanner.planAddingTrash(to: added.items)
    #expect(duplicate.items == added.items)
    #expect(duplicate.addedCount == 0)
    #expect(duplicate.skippedCount == 1)
  }

  @Test("Duplicated items keep their custom icon reference")
  func duplicatedKeepsCustomIconReference() {
    var item = DockItem(kind: .application, path: "/Applications/One.app", label: "One")
    item.customIconReference = String(repeating: "a", count: 64)

    let copy = item.duplicated()

    #expect(copy.id != item.id)
    #expect(copy.customIconReference == item.customIconReference)
    #expect(copy.bookmarkData == item.bookmarkData)
  }

  @Test("Display labels prefer the user label, then the file name, without the app extension")
  func displayLabelRule() {
    let application = DockItem(kind: .application, path: "/Applications/Notes.app")
    let labelled = DockItem(
      kind: .application,
      path: "/Applications/Notes.app",
      label: "  Notes  "
    )
    let document = DockItem(kind: .document, path: "/tmp/Report.pdf")
    let trash = DockItem.trash()
    let stack = DockItem.downloadsStack(label: nil)

    #expect(application.displayLabel == "Notes")
    #expect(labelled.displayLabel == "Notes")
    #expect(document.displayLabel == "Report.pdf")
    #expect(trash.displayLabel == "Trash")
    #expect(stack.displayLabel == "Downloads")
    #expect(
      DockItem.displayLabel(label: nil, kind: .application, fileName: "Notes.app") == "Notes"
    )
  }

  private func makeDockItemTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("freedock-items-\(UUID().uuidString)")
    try FileManager.default.createDirectory(
      at: url,
      withIntermediateDirectories: true
    )
    return url
  }
}
