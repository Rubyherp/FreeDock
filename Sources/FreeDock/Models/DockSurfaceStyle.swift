import Foundation

/// The five fields that describe a dock's surface appearance. `DockConfig` and
/// `DockTheme` both store one, so a theme is exactly a named surface style.
struct DockSurfaceStyle: Codable, Equatable, Sendable {
  var appearance: DockAppearance
  var surfaceOpacity: Double
  var blurStyle: DockBlurStyle
  var cornerRadius: Double
  var shadowStrength: Double

  init(
    appearance: DockAppearance = .glass,
    surfaceOpacity: Double = 1,
    blurStyle: DockBlurStyle = .regular,
    cornerRadius: Double = 18,
    shadowStrength: Double = 1
  ) {
    self.appearance = appearance
    self.surfaceOpacity = DockConfig.clamp(
      surfaceOpacity,
      to: DockConfig.surfaceOpacityRange
    )
    self.blurStyle = blurStyle
    self.cornerRadius = DockConfig.clamp(
      cornerRadius,
      to: DockConfig.cornerRadiusRange
    )
    self.shadowStrength = DockConfig.clamp(
      shadowStrength,
      to: DockConfig.shadowStrengthRange
    )
  }

  private enum CodingKeys: String, CodingKey {
    case appearance
    case surfaceOpacity
    case blurStyle
    case cornerRadius
    case shadowStrength
  }

  /// Reads the flat style keys from a configuration or theme document,
  /// tolerating a missing field with the same defaults both types always used.
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      appearance: (try? container.decode(
        DockAppearance.self,
        forKey: .appearance
      )) ?? .glass,
      surfaceOpacity: try container.decodeIfPresent(
        Double.self,
        forKey: .surfaceOpacity
      ) ?? 1,
      blurStyle: (try? container.decode(
        DockBlurStyle.self,
        forKey: .blurStyle
      )) ?? .regular,
      cornerRadius: try container.decodeIfPresent(
        Double.self,
        forKey: .cornerRadius
      ) ?? 18,
      shadowStrength: try container.decodeIfPresent(
        Double.self,
        forKey: .shadowStrength
      ) ?? 1
    )
  }
}

extension DockConfig {
  /// Applying a saved theme replaces only the surface fields.
  mutating func apply(theme: DockTheme) {
    surfaceStyle = theme.surfaceStyle
  }
}
