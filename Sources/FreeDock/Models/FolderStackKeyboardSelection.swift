import AppKit

enum FolderStackKeyboardSelection {
  static func destination(
    for key: UInt16, modifiers: NSEvent.ModifierFlags = [],
    from index: Int, count: Int, columns: Int = 1
  ) -> Int? {
    guard count > 0,
      modifiers.intersection([.command, .control, .option]).isEmpty
    else { return nil }
    let step: Int
    switch key {
    case DockKeyCode.leftArrow: step = -1
    case DockKeyCode.rightArrow: step = 1
    case DockKeyCode.downArrow: step = max(1, columns)
    case DockKeyCode.upArrow: step = -max(1, columns)
    case DockKeyCode.tab: step = modifiers.contains(.shift) ? -1 : 1
    default: return nil
    }
    return (index + step).clamped(to: 0...(count - 1))
  }
}
