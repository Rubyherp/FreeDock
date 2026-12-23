import Foundation
import Testing

@testable import FreeDock

@Suite("Dock file drop preflight")
struct DockFileDropPreflightTests {
  @Test("Each resolved target maps to the badge the item shows")
  func presentationByTarget() {
    #expect(DockFileDropPreflight.presentation(for: .folder(acceptsDrop: true)) == .open)
    #expect(DockFileDropPreflight.presentation(for: .folder(acceptsDrop: false)) == .rejected)
    #expect(DockFileDropPreflight.presentation(for: .trash(acceptsDrop: true)) == .trash)
    #expect(DockFileDropPreflight.presentation(for: .trash(acceptsDrop: false)) == .rejected)
    #expect(DockFileDropPreflight.presentation(for: .pinnedItems(canAdd: true)) == .pin)
    #expect(DockFileDropPreflight.presentation(for: .pinnedItems(canAdd: false)) == .rejected)
    #expect(DockFileDropPreflight.presentation(for: .application(canOpen: true)) == .open)
    #expect(DockFileDropPreflight.presentation(for: .application(canOpen: false)) == .rejected)
  }

  @Test("Opening announcements distinguish applications from folder transfers")
  func openAnnouncements() {
    #expect(
      DockFileDropPreflight.announcement(
        for: .open,
        applicationName: "Preview",
        itemKind: .document,
        itemCount: 1,
        dockName: "Everyday"
      ) == "Preview can open 1 item."
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .open,
        applicationName: "Preview",
        itemKind: .document,
        itemCount: 3,
        dockName: "Everyday"
      ) == "Preview can open 3 items."
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .open,
        applicationName: "Downloads",
        itemKind: .folder,
        itemCount: 2,
        dockName: "Everyday"
      ) == "Move 2 items into Downloads. Hold Option to copy."
    )
  }

  @Test("Pin, reject and trash announcements name the destination")
  func otherAnnouncements() {
    #expect(
      DockFileDropPreflight.announcement(
        for: .pin,
        applicationName: "Preview",
        itemKind: .application,
        itemCount: 2,
        dockName: "Everyday"
      ) == "Add 2 items to Everyday."
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .pin,
        applicationName: "Preview",
        itemKind: .application,
        itemCount: 1,
        dockName: "Everyday"
      ) == "Add 1 item to Everyday."
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .trash,
        applicationName: "Trash",
        itemKind: .trash,
        itemCount: 4,
        dockName: "Everyday"
      ) == "Move 4 items to Trash."
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .rejected,
        applicationName: "Preview",
        itemKind: .application,
        itemCount: 2,
        dockName: "Everyday"
      ) == "Drop unavailable for Preview."
    )
  }

  @Test("Checking stays silent and an empty count is announced as one item")
  func checkingAndEmptyCount() {
    #expect(
      DockFileDropPreflight.announcement(
        for: .checking,
        applicationName: "Preview",
        itemKind: .application,
        itemCount: 2,
        dockName: "Everyday"
      ) == nil
    )
    #expect(
      DockFileDropPreflight.announcement(
        for: .trash,
        applicationName: "Trash",
        itemKind: .trash,
        itemCount: 0,
        dockName: "Everyday"
      ) == "Move 1 item to Trash."
    )
  }

  @Test("App bundles pin as dock items and plain files do not")
  func pinClassification() {
    #expect(
      DockFileDropPreflight.shouldPinAsDockItem(
        URL(fileURLWithPath: "/Applications/Preview.app")
      )
    )
    let plainFile = FileManager.default.temporaryDirectory
      .appendingPathComponent("\(UUID().uuidString).pdf")
    #expect(!DockFileDropPreflight.shouldPinAsDockItem(plainFile))
  }
}
