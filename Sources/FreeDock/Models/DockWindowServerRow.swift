import CoreGraphics
import Foundation

/// One typed row of a `CGWindowListCopyWindowInfo` result.
///
/// The window server hands out untyped dictionaries; both the thumbnail
/// extractor and the fullscreen cover check need the same handful of fields
/// from them, so the decoding lives here. A field the dictionary does not
/// carry stays `nil` and every consumer keeps its own acceptance rules.
struct DockWindowServerRow: Sendable {
  let sourceOrder: Int
  let processIdentifier: pid_t?
  let windowID: CGWindowID?
  let layer: Int?
  let title: String?
  let frame: CGRect?
  let isShareable: Bool
  let alpha: Double
  let isOnScreen: Bool

  /// Decodes every row in `rawWindows`, keeping each row's index in the list
  /// as its `sourceOrder`.
  static func rows(from rawWindows: [[String: Any]]) -> [DockWindowServerRow] {
    rawWindows.enumerated().map { sourceOrder, values in
      DockWindowServerRow(sourceOrder: sourceOrder, values: values)
    }
  }

  private init(sourceOrder: Int, values: [String: Any]) {
    self.sourceOrder = sourceOrder
    processIdentifier = (values[kCGWindowOwnerPID as String] as? NSNumber)
      .map { pid_t($0.int32Value) }
    windowID = (values[kCGWindowNumber as String] as? NSNumber)
      .map { CGWindowID($0.uint32Value) }
    layer = (values[kCGWindowLayer as String] as? NSNumber)?.intValue
    title = values[kCGWindowName as String] as? String
    frame = Self.windowFrame(values[kCGWindowBounds as String])
    isShareable = Self.isShareable(values[kCGWindowSharingState as String])
    alpha = (values[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
    isOnScreen =
      (values[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue ?? false
  }

  private static func isShareable(_ value: Any?) -> Bool {
    // Discovery and pixel capture have separate permission paths. Only
    // an explicit `.none` is authoritative; a missing value must not hide
    // an otherwise valid metadata-only window card.
    guard let value else {
      return true
    }
    guard
      let sharingState =
        (value as? NSNumber)?.uint32Value
    else {
      return false
    }
    return sharingState
      != CGWindowSharingType.none.rawValue
  }

  private static func windowFrame(_ value: Any?) -> CGRect? {
    guard let dictionary = value as? NSDictionary else {
      return nil
    }
    var frame = CGRect.zero
    guard
      CGRectMakeWithDictionaryRepresentation(
        dictionary,
        &frame
      )
    else {
      return nil
    }
    return frame
  }
}
