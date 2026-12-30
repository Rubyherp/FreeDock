import SwiftUI

enum DockAppearance: String, Codable, CaseIterable, Equatable, Sendable {
  case glass
  case light
  case dark

  var displayName: String {
    rawValue.capitalized
  }

  /// Text and glyph colour drawn over the dock surface.
  var foregroundColor: Color {
    switch self {
    case .glass: return .primary
    case .light: return .black
    case .dark: return .white
    }
  }

  /// Opaque surface fill behind the dock's items. Glass uses it only when
  /// transparency is reduced; otherwise it draws the blur material.
  var fillColor: Color {
    switch self {
    case .glass: return Color(nsColor: .windowBackgroundColor)
    case .light: return Color(red: 0.97, green: 0.97, blue: 0.98)
    case .dark: return Color(red: 0.13, green: 0.13, blue: 0.15)
    }
  }

  /// Icon tint inside the appearance picker's miniature dock preview.
  var previewIconColor: Color {
    switch self {
    case .glass: return .primary.opacity(0.3)
    case .light: return .black.opacity(0.3)
    case .dark: return .white.opacity(0.65)
    }
  }
}
