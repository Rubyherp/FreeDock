import Foundation

/// What a Finder drop onto a dock item would do. Resolved before the drop is
/// claimed so the item can show its outcome badge without side effects.
enum ApplicationFileDropPresentation: Equatable, Sendable {
  case checking
  case open
  case pin
  case trash
  case rejected
}

/// What the drop target already established about the dropped URLs.
///
/// The view answers the effectful questions (folder validation, trash
/// capability, pin planning and application openability); the planner owns
/// the order in which those answers decide the outcome and the text VoiceOver
/// announces for it.
enum DockFileDropPreflightTarget: Equatable, Sendable {
  /// A folder destination that already checked whether it accepts the drop.
  case folder(acceptsDrop: Bool)
  /// The Trash, which reported whether it can take the dropped files.
  case trash(acceptsDrop: Bool)
  /// One or more of the dropped URLs are dock items to pin; `canAdd` mirrors
  /// what the pin plan would add.
  case pinnedItems(canAdd: Bool)
  /// The target application reported whether it can open the dropped files.
  case application(canOpen: Bool)
}

enum DockFileDropPreflight {
  /// Classifies a dropped URL for the preflight: app bundles are pinned, as is
  /// anything the dock resolves to an application.
  static func shouldPinAsDockItem(_ url: URL) -> Bool {
    url.pathExtension.caseInsensitiveCompare("app") == .orderedSame
      || DockItem.pinnedItem(at: url)?.kind == .application
  }

  /// The outcome badge a completed preflight shows.
  static func presentation(
    for target: DockFileDropPreflightTarget
  ) -> ApplicationFileDropPresentation {
    switch target {
    case .folder(let acceptsDrop):
      return acceptsDrop ? .open : .rejected
    case .trash(let acceptsDrop):
      return acceptsDrop ? .trash : .rejected
    case .pinnedItems(let canAdd):
      return canAdd ? .pin : .rejected
    case .application(let canOpen):
      return canOpen ? .open : .rejected
    }
  }

  /// The VoiceOver announcement for a resolved outcome, or `nil` while the
  /// preflight is still checking.
  static func announcement(
    for presentation: ApplicationFileDropPresentation,
    applicationName: String,
    itemKind: DockItemKind,
    itemCount: Int,
    dockName: String
  ) -> String? {
    let count = max(1, itemCount)
    let noun = count == 1 ? "item" : "items"
    switch presentation {
    case .checking:
      return nil
    case .open:
      return itemKind == .folder
        ? "Move \(count) \(noun) into \(applicationName). Hold Option to copy."
        : "\(applicationName) can open \(count) \(noun)."
    case .pin:
      return "Add \(count) \(noun) to \(dockName)."
    case .rejected:
      return "Drop unavailable for \(applicationName)."
    case .trash:
      return "Move \(count) \(noun) to Trash."
    }
  }
}
