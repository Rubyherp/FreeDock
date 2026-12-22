import Foundation

struct DockTheme: Codable, Identifiable, Equatable, Sendable {
  var id: UUID
  var name: String
  var surfaceStyle: DockSurfaceStyle

  var appearance: DockAppearance {
    get { surfaceStyle.appearance }
    set { surfaceStyle.appearance = newValue }
  }

  var surfaceOpacity: Double {
    get { surfaceStyle.surfaceOpacity }
    set { surfaceStyle.surfaceOpacity = newValue }
  }

  var blurStyle: DockBlurStyle {
    get { surfaceStyle.blurStyle }
    set { surfaceStyle.blurStyle = newValue }
  }

  var cornerRadius: Double {
    get { surfaceStyle.cornerRadius }
    set { surfaceStyle.cornerRadius = newValue }
  }

  var shadowStrength: Double {
    get { surfaceStyle.shadowStrength }
    set { surfaceStyle.shadowStrength = newValue }
  }

  init(
    id: UUID = UUID(),
    name: String,
    appearance: DockAppearance,
    surfaceOpacity: Double,
    blurStyle: DockBlurStyle,
    cornerRadius: Double,
    shadowStrength: Double
  ) {
    self.init(
      id: id,
      name: name,
      style: DockSurfaceStyle(
        appearance: appearance,
        surfaceOpacity: surfaceOpacity,
        blurStyle: blurStyle,
        cornerRadius: cornerRadius,
        shadowStrength: shadowStrength
      )
    )
  }

  private init(id: UUID, name: String, style: DockSurfaceStyle) {
    self.id = id
    self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    self.surfaceStyle = style
  }

  init(id: UUID = UUID(), name: String, dock: DockConfig) {
    self.init(id: id, name: name, style: dock.surfaceStyle)
  }

  func apply(to dock: inout DockConfig) {
    dock.apply(theme: self)
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case name
    case appearance
    case surfaceOpacity
    case blurStyle
    case cornerRadius
    case shadowStrength
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(surfaceStyle.appearance, forKey: .appearance)
    try container.encode(surfaceStyle.surfaceOpacity, forKey: .surfaceOpacity)
    try container.encode(surfaceStyle.blurStyle, forKey: .blurStyle)
    try container.encode(surfaceStyle.cornerRadius, forKey: .cornerRadius)
    try container.encode(surfaceStyle.shadowStrength, forKey: .shadowStrength)
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      id: try container.decode(UUID.self, forKey: .id),
      name: try container.decode(String.self, forKey: .name),
      style: try DockSurfaceStyle(from: decoder)
    )
  }
}
