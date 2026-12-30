import Carbon.HIToolbox
import Cocoa
import SwiftUI
import UniformTypeIdentifiers

extension AppDelegate {
  func promptToSaveDockTheme(from dockID: UUID) {
    guard
      let dock = configManager.config.docks.first(where: {
        $0.id == dockID
      })
    else { return }
    guard
      let proposedValue = promptForName(
        title: "Save Appearance Theme",
        message:
          "Save this dock’s style, opacity, blur, corners, and shadow for reuse on any dock or profile.",
        initialValue: "\(dock.name) Style",
        errorTitle: "Theme Not Saved",
        errorStyle: .warning,
        validate: { proposedValue in
          if proposedValue.isEmpty {
            return "Theme names cannot be empty."
          }
          let duplicate = configManager.config.themes.contains {
            $0.name.compare(
              proposedValue,
              options: [.caseInsensitive, .diacriticInsensitive]
            ) == .orderedSame
          }
          if duplicate {
            return "A theme named “\(proposedValue)” already exists."
          }
          return nil
        }
      )
    else { return }

    configManager.config.themes.append(
      DockTheme(name: proposedValue, dock: dock)
    )
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func applyDockTheme(_ themeID: UUID, to dockID: UUID) {
    guard
      let theme = configManager.config.themes.first(where: {
        $0.id == themeID
      }),
      let index = configManager.config.docks.firstIndex(where: {
        $0.id == dockID
      })
    else { return }

    let previous = configManager.config.docks[index]
    var updated = previous
    theme.apply(to: &updated)
    guard updated != previous else { return }
    configManager.config.docks[index] = updated
    preferencesStore?.replaceDock(updated)
    reconcileDockRuntime(from: previous, to: updated)
    configManager.save()
    refreshPreferencesSnapshot()
  }

  func confirmAndDeleteDockTheme(_ themeID: UUID) {
    guard
      let index = configManager.config.themes.firstIndex(where: {
        $0.id == themeID
      })
    else { return }
    let theme = configManager.config.themes[index]
    let alert = NSAlert()
    alert.icon = NSApp.applicationIconImage
    alert.alertStyle = .warning
    alert.messageText = "Delete “\(theme.name)”?"
    alert.informativeText = "Docks already using this appearance will not change."
    alert.addButton(withTitle: "Cancel")
    let deleteButton = alert.addButton(withTitle: "Delete")
    deleteButton.hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return }

    registerUndo("Delete Theme") { target in
      let insertionIndex = min(index, target.configManager.config.themes.count)
      target.configManager.config.themes.insert(theme, at: insertionIndex)
      target.configManager.save()
      target.refreshPreferencesSnapshot()
    }
    configManager.config.themes.remove(at: index)
    configManager.save()
    rebuildMenu()
  }
}
