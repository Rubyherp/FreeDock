import AppKit

@MainActor
enum ApplicationMenu {
  static func make() -> NSMenu {
    let menu = NSMenu()
    let appMenu = NSMenu(title: "FreeDock")
    appMenu.addItem(
      withTitle: "Quit FreeDock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
    )
    let fileMenu = NSMenu(title: "File")
    fileMenu.addItem(
      withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    let editMenu = NSMenu(title: "Edit")
    let editItems: [(String, String, String, NSEvent.ModifierFlags)] = [
      ("Undo", "undo:", "z", .command),
      ("Redo", "redo:", "z", [.command, .shift]),
      ("Cut", "cut:", "x", .command),
      ("Copy", "copy:", "c", .command),
      ("Paste", "paste:", "v", .command),
      ("Select All", "selectAll:", "a", .command),
    ]
    for (title, action, key, modifiers) in editItems {
      let item = editMenu.addItem(
        withTitle: title, action: Selector(action), keyEquivalent: key)
      item.keyEquivalentModifierMask = modifiers
    }
    for submenu in [appMenu, fileMenu, editMenu] {
      let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
      item.submenu = submenu
      menu.addItem(item)
    }
    return menu
  }
}
