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

  /// Runs the shared name prompt: Save/Cancel around a text field, trimming
  /// the value and re-asking while `validate` returns an error message.
  func promptForName(
    title: String,
    message: String,
    initialValue: String,
    errorTitle: String,
    errorStyle: NSAlert.Style = .informational,
    validate: (String) -> String?
  ) -> String? {
    var proposedValue = initialValue

    while true {
      let alert = NSAlert()
      alert.icon = NSApp.applicationIconImage
      alert.messageText = title
      alert.informativeText = message

      let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
      field.stringValue = proposedValue
      field.selectText(nil)
      alert.accessoryView = field
      alert.addButton(withTitle: "Save")
      alert.addButton(withTitle: "Cancel")

      guard alert.runModal() == .alertFirstButtonReturn else { return nil }
      proposedValue = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

      if let error = validate(proposedValue) {
        presentNotice(title: errorTitle, message: error, style: errorStyle)
        continue
      }
      return proposedValue
    }
  }
}
