import Carbon.HIToolbox

/// Virtual key codes used by FreeDock's keyboard handling, named instead of raw
/// Carbon values.
enum DockKeyCode {
  static let tab = UInt16(kVK_Tab)
  static let escape = UInt16(kVK_Escape)
  static let leftArrow = UInt16(kVK_LeftArrow)
  static let rightArrow = UInt16(kVK_RightArrow)
  static let upArrow = UInt16(kVK_UpArrow)
  static let downArrow = UInt16(kVK_DownArrow)
}
