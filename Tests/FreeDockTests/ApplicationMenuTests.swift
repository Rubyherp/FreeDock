import AppKit
import Testing

@testable import FreeDock

@MainActor
@Suite("Application menu")
struct ApplicationMenuTests {
  @Test("Edit items carry explicit modifier flags")
  func editItemsCarryExplicitModifiers() throws {
    let menu = ApplicationMenu.make()
    let editMenu = try #require(
      menu.items.first { $0.title == "Edit" }?.submenu
    )
    let undo = try #require(editMenu.items.first { $0.title == "Undo" })
    let redo = try #require(editMenu.items.first { $0.title == "Redo" })

    #expect(undo.keyEquivalent == "z")
    #expect(undo.keyEquivalentModifierMask == [.command])
    #expect(redo.keyEquivalent == "z")
    #expect(redo.keyEquivalentModifierMask == [.command, .shift])
  }
}
