import Cocoa

extension AppDelegate {
  /// Shows a single-button notice. Alerts that ask the user to choose between
  /// actions keep their own multi-button setup.
  func presentNotice(
    title: String,
    message: String,
    style: NSAlert.Style = .informational
  ) {
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = style
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }
}
