import AppKit

@MainActor
final class FolderStackInteraction {
  var handleKey: ((UInt16, NSEvent.ModifierFlags) -> Bool)?
}
