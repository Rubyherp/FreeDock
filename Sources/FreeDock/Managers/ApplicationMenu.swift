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
    for (title, action, key) in [
      ("Undo", "undo:", "z"), ("Redo", "redo:", "Z"),
      ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
      ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
    ] {
      let item = editMenu.addItem(
        withTitle: title, action: Selector(action), keyEquivalent: key.lowercased())
      item.keyEquivalentModifierMask = key == "Z" ? [.command, .shift] : [.command]
    }
    for submenu in [appMenu, fileMenu, editMenu] {
      let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
      item.submenu = submenu
      menu.addItem(item)
    }
    return menu
  }
}
