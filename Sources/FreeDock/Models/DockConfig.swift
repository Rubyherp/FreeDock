import Foundation

struct DockSettings: Equatable, Sendable {
  var orientation: Orientation = .horizontal
  var iconSize: Double = 48
  var magnificationEnabled: Bool = true
  var magnification: Double = 1.30
  var itemSpacing: Double = 3
  var appearance: DockAppearance = .glass
  var surfaceOpacity: Double = 1
  var blurStyle: DockBlurStyle = .regular
  var cornerRadius: Double = 18
  var shadowStrength: Double = 1
  var showRunningIndicators: Bool = true
  var showDynamicApplications: Bool = false
  var dynamicApplicationLimit: Int = 5
  var autoHideWhenDocked: Bool = true
  var autoHideDelay: Double = 1
  var revealDelay: Double = 0.15
  var hideInFullscreen: Bool = false
  var quickLaunchAllDocks: Bool = false
}

/// One preference field as a pair of matching key paths into `DockConfig` and
/// `DockSettings`. Both conversions walk the single table in `DockConfig`, so a
/// new preference cannot be mapped in one direction and missed in the other.
private struct DockPreferenceField {
  let apply: (DockSettings, inout DockConfig) -> Void
  let read: (DockConfig, inout DockSettings) -> Void
}

private func preferenceField<Value>(
  _ configPath: WritableKeyPath<DockConfig, Value>,
  _ settingsPath: WritableKeyPath<DockSettings, Value>,
  normalize: @escaping (Value) -> Value = { $0 }
) -> DockPreferenceField {
  DockPreferenceField(
    apply: { settings, config in
      config[keyPath: configPath] = normalize(settings[keyPath: settingsPath])
    },
    read: { config, settings in
      settings[keyPath: settingsPath] = config[keyPath: configPath]
    }
  )
}

struct DockConfig: Codable, Identifiable, Equatable, Sendable {
  static let iconSizeRange = 16.0...128.0
  static let magnificationRange = 1.0...1.75
  static let itemSpacingRange = 0.0...24.0
  static let surfaceOpacityRange = 0.30...1.0
  static let cornerRadiusRange = 8.0...32.0
  static let shadowStrengthRange = 0.0...2.0
  static let autoHideDelayRange = 0.1...5.0
  static let revealDelayRange = 0.0...2.0
  static let dynamicApplicationLimitRange = 1...10

  var id: UUID
  var name: String
  var position: CGPoint
  var displayPlacement: DockDisplayPlacement?
  var orientation: Orientation
  var iconSize: Double
  var items: [DockItem]
  var autoHideWhenDocked: Bool
  var magnificationEnabled: Bool
  var magnification: Double
  var itemSpacing: Double
  var surfaceStyle: DockSurfaceStyle
  var showRunningIndicators: Bool
  var showDynamicApplications: Bool
  var dynamicApplicationLimit: Int
  var autoHideDelay: Double
  var revealDelay: Double
  var hideInFullscreen: Bool
  var quickLaunchAllDocks: Bool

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
    id: UUID = UUID(), name: String, position: CGPoint = .zero,
    displayPlacement: DockDisplayPlacement? = nil,
    orientation: Orientation = .horizontal, iconSize: Double = 48,
    items: [DockItem] = [], autoHideWhenDocked: Bool = true,
    magnificationEnabled: Bool = true, magnification: Double = 1.30,
    itemSpacing: Double = 3, appearance: DockAppearance = .glass,
    surfaceOpacity: Double = 1, blurStyle: DockBlurStyle = .regular,
    cornerRadius: Double = 18, shadowStrength: Double = 1,
    showRunningIndicators: Bool = true,
    showDynamicApplications: Bool = false,
    dynamicApplicationLimit: Int = 5,
    autoHideDelay: Double = 1,
    revealDelay: Double = 0.15,
    hideInFullscreen: Bool = false,
    quickLaunchAllDocks: Bool = false
  ) {
    self.id = id
    self.name = name
    self.position = position
    self.displayPlacement = displayPlacement
    self.orientation = orientation
    self.iconSize = Self.clamp(iconSize, to: Self.iconSizeRange)
    self.items = items
    self.autoHideWhenDocked = autoHideWhenDocked
    self.magnificationEnabled = magnificationEnabled
    self.magnification = Self.clamp(magnification, to: Self.magnificationRange)
    self.itemSpacing = Self.clamp(itemSpacing, to: Self.itemSpacingRange)
    self.surfaceStyle = DockSurfaceStyle(
      appearance: appearance,
      surfaceOpacity: surfaceOpacity,
      blurStyle: blurStyle,
      cornerRadius: cornerRadius,
      shadowStrength: shadowStrength
    )
    self.showRunningIndicators = showRunningIndicators
    self.showDynamicApplications = showDynamicApplications
    self.dynamicApplicationLimit = Self.clamp(
      dynamicApplicationLimit,
      to: Self.dynamicApplicationLimitRange
    )
    self.autoHideDelay = Self.clamp(autoHideDelay, to: Self.autoHideDelayRange)
    self.revealDelay = Self.clamp(revealDelay, to: Self.revealDelayRange)
    self.hideInFullscreen = hideInFullscreen
    self.quickLaunchAllDocks = quickLaunchAllDocks
    normalizeDisplayPlacementEdge()
  }

  static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
    min(max(value, range.lowerBound), range.upperBound)
  }

  static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
    min(max(value, range.lowerBound), range.upperBound)
  }

  static var defaultSettings: DockSettings {
    DockSettings(DockConfig(name: "Defaults"))
  }

  var settings: DockSettings {
    DockSettings(self)
  }

  mutating func apply(settings: DockSettings) {
    self = DockConfig(
      settings: settings,
      id: id,
      name: name,
      position: position,
      displayPlacement: displayPlacement,
      items: items
    )
  }

  mutating func normalizeDisplayPlacementEdge() {
    displayPlacement = displayPlacement?.respecting(
      orientation: orientation,
      autoHideWhenDocked: autoHideWhenDocked
    )
  }

  func duplicated(name: String, position: CGPoint) -> DockConfig {
    var copy = self
    copy.id = UUID()
    copy.name = name
    copy.position = position
    copy.items = items.map { $0.duplicated() }
    copy.normalizeDisplayPlacementEdge()
    return copy
  }

  private enum CodingKeys: String, CodingKey {
    case id
    case name
    case position
    case displayPlacement
    case orientation
    case iconSize
    case items
    case autoHideWhenDocked
    case magnificationEnabled
    case magnification
    case itemSpacing
    case appearance
    case surfaceOpacity
    case blurStyle
    case cornerRadius
    case shadowStrength
    case showRunningIndicators
    case showDynamicApplications
    case dynamicApplicationLimit
    case autoHideDelay
    case revealDelay
    case hideInFullscreen
    case quickLaunchAllDocks
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(position, forKey: .position)
    try container.encodeIfPresent(displayPlacement, forKey: .displayPlacement)
    try container.encode(orientation, forKey: .orientation)
    try container.encode(iconSize, forKey: .iconSize)
    try container.encode(items, forKey: .items)
    try container.encode(autoHideWhenDocked, forKey: .autoHideWhenDocked)
    try container.encode(magnificationEnabled, forKey: .magnificationEnabled)
    try container.encode(magnification, forKey: .magnification)
    try container.encode(itemSpacing, forKey: .itemSpacing)
    try container.encode(surfaceStyle.appearance, forKey: .appearance)
    try container.encode(surfaceStyle.surfaceOpacity, forKey: .surfaceOpacity)
    try container.encode(surfaceStyle.blurStyle, forKey: .blurStyle)
    try container.encode(surfaceStyle.cornerRadius, forKey: .cornerRadius)
    try container.encode(surfaceStyle.shadowStrength, forKey: .shadowStrength)
    try container.encode(showRunningIndicators, forKey: .showRunningIndicators)
    try container.encode(showDynamicApplications, forKey: .showDynamicApplications)
    try container.encode(dynamicApplicationLimit, forKey: .dynamicApplicationLimit)
    try container.encode(autoHideDelay, forKey: .autoHideDelay)
    try container.encode(revealDelay, forKey: .revealDelay)
    try container.encode(hideInFullscreen, forKey: .hideInFullscreen)
    try container.encode(quickLaunchAllDocks, forKey: .quickLaunchAllDocks)
  }

  /// Config files created before edge auto-hide existed keep the new default behavior.
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // A missing or malformed identifier must not fail the whole config decode.
    let id = (try? container.decodeIfPresent(UUID.self, forKey: .id)) ?? UUID()
    let name = try container.decode(String.self, forKey: .name)
    let position = try container.decode(CGPoint.self, forKey: .position)
    let displayPlacement = try? container.decode(
      DockDisplayPlacement.self,
      forKey: .displayPlacement
    )
    // Items are decoded one element at a time so a single malformed entry is
    // skipped instead of failing the whole config. Tolerance has a floor: a
    // present-but-unreadable items list must fail the decode instead of becoming
    // an empty dock.
    let items: [DockItem]
    switch container.tolerantArrayOutcome(DockItem.self, forKey: .items) {
    case .absent:
      items = []
    case .decoded(let decodedItems):
      items = decodedItems
    case .corrupt:
      throw DecodingError.dataCorruptedError(
        forKey: .items,
        in: container,
        debugDescription: "items key present but no item could be decoded"
      )
    }
    var settings = DockSettings()
    settings.orientation = try container.decode(Orientation.self, forKey: .orientation)
    settings.iconSize = try container.decode(Double.self, forKey: .iconSize)
    settings.autoHideWhenDocked =
      try container.decodeIfPresent(Bool.self, forKey: .autoHideWhenDocked) ?? true
    settings.magnificationEnabled =
      try container.decodeIfPresent(Bool.self, forKey: .magnificationEnabled) ?? true
    settings.magnification =
      try container.decodeIfPresent(Double.self, forKey: .magnification) ?? 1.30
    settings.itemSpacing =
      try container.decodeIfPresent(Double.self, forKey: .itemSpacing) ?? 3
    settings.appearance =
      (try? container.decode(DockAppearance.self, forKey: .appearance)) ?? .glass
    settings.surfaceOpacity =
      try container.decodeIfPresent(Double.self, forKey: .surfaceOpacity) ?? 1
    settings.blurStyle =
      (try? container.decode(DockBlurStyle.self, forKey: .blurStyle)) ?? .regular
    settings.cornerRadius =
      try container.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 18
    settings.shadowStrength =
      try container.decodeIfPresent(Double.self, forKey: .shadowStrength) ?? 1
    settings.showRunningIndicators =
      try container.decodeIfPresent(Bool.self, forKey: .showRunningIndicators) ?? true
    settings.showDynamicApplications =
      try container.decodeIfPresent(Bool.self, forKey: .showDynamicApplications) ?? false
    settings.dynamicApplicationLimit =
      try container.decodeIfPresent(Int.self, forKey: .dynamicApplicationLimit) ?? 5
    settings.autoHideDelay =
      try container.decodeIfPresent(Double.self, forKey: .autoHideDelay) ?? 1
    settings.revealDelay =
      try container.decodeIfPresent(Double.self, forKey: .revealDelay) ?? 0.15
    settings.hideInFullscreen =
      try container.decodeIfPresent(Bool.self, forKey: .hideInFullscreen) ?? false
    settings.quickLaunchAllDocks =
      try container.decodeIfPresent(Bool.self, forKey: .quickLaunchAllDocks) ?? false
    self.init(
      settings: settings,
      id: id,
      name: name,
      position: position,
      displayPlacement: displayPlacement,
      items: items
    )
  }
}

extension DockConfig {
  /// The 18 preference fields, each as matching writable key paths into
  /// `DockConfig` and `DockSettings`. Clamps live here so every conversion
  /// (`apply(settings:)`, decode, restore) agrees on the normalised value.
  fileprivate static var preferenceFields: [DockPreferenceField] {
    [
      preferenceField(\.orientation, \.orientation),
      preferenceField(\.iconSize, \.iconSize) {
        Self.clamp($0, to: Self.iconSizeRange)
      },
      preferenceField(\.magnificationEnabled, \.magnificationEnabled),
      preferenceField(\.magnification, \.magnification) {
        Self.clamp($0, to: Self.magnificationRange)
      },
      preferenceField(\.itemSpacing, \.itemSpacing) {
        Self.clamp($0, to: Self.itemSpacingRange)
      },
      preferenceField(\.appearance, \.appearance),
      preferenceField(\.surfaceOpacity, \.surfaceOpacity) {
        Self.clamp($0, to: Self.surfaceOpacityRange)
      },
      preferenceField(\.blurStyle, \.blurStyle),
      preferenceField(\.cornerRadius, \.cornerRadius) {
        Self.clamp($0, to: Self.cornerRadiusRange)
      },
      preferenceField(\.shadowStrength, \.shadowStrength) {
        Self.clamp($0, to: Self.shadowStrengthRange)
      },
      preferenceField(\.showRunningIndicators, \.showRunningIndicators),
      preferenceField(\.showDynamicApplications, \.showDynamicApplications),
      preferenceField(\.dynamicApplicationLimit, \.dynamicApplicationLimit) {
        Self.clamp($0, to: Self.dynamicApplicationLimitRange)
      },
      preferenceField(\.autoHideWhenDocked, \.autoHideWhenDocked),
      preferenceField(\.autoHideDelay, \.autoHideDelay) {
        Self.clamp($0, to: Self.autoHideDelayRange)
      },
      preferenceField(\.revealDelay, \.revealDelay) {
        Self.clamp($0, to: Self.revealDelayRange)
      },
      preferenceField(\.hideInFullscreen, \.hideInFullscreen),
      preferenceField(\.quickLaunchAllDocks, \.quickLaunchAllDocks),
    ]
  }

  /// The one settings → config conversion. Clamping comes from the field
  /// table, and the placement edge is normalised once against the final
  /// orientation and auto-hide choice.
  init(
    settings: DockSettings,
    id: UUID = UUID(),
    name: String = "Defaults",
    position: CGPoint = .zero,
    displayPlacement: DockDisplayPlacement? = nil,
    items: [DockItem] = []
  ) {
    self.init(id: id, name: name, position: position, items: items)
    for field in Self.preferenceFields {
      field.apply(settings, &self)
    }
    self.displayPlacement = displayPlacement
    normalizeDisplayPlacementEdge()
  }
}

extension DockSettings {
  /// The config → settings conversion; the inverse reads through the same
  /// field table as `DockConfig.init(settings:)`.
  init(_ config: DockConfig) {
    self.init()
    for field in DockConfig.preferenceFields {
      field.read(config, &self)
    }
  }
}
