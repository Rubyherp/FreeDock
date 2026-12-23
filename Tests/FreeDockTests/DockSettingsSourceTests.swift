import Foundation
import Testing

@testable import FreeDock

@Suite("Dock settings source")
struct DockSettingsSourceTests {
  private func expected(_ mutate: (inout DockSettings) -> Void) -> DockSettings {
    var settings = DockConfig.defaultSettings
    mutate(&settings)
    return settings
  }

  @Test("Every preference change lands on the matching settings field")
  func everyPreferenceChangeUpdatesSettings() {
    let cases: [(change: DockPreferenceChange, expected: DockSettings)] = [
      (.orientation(.vertical), expected { $0.orientation = .vertical }),
      (.iconSize(64), expected { $0.iconSize = 64 }),
      (.magnificationEnabled(false), expected { $0.magnificationEnabled = false }),
      (.magnification(1.5), expected { $0.magnification = 1.5 }),
      (.itemSpacing(8), expected { $0.itemSpacing = 8 }),
      (.appearance(.dark), expected { $0.appearance = .dark }),
      (.surfaceOpacity(0.55), expected { $0.surfaceOpacity = 0.55 }),
      (.blurStyle(.strong), expected { $0.blurStyle = .strong }),
      (.cornerRadius(24), expected { $0.cornerRadius = 24 }),
      (.shadowStrength(1.5), expected { $0.shadowStrength = 1.5 }),
      (.showRunningIndicators(false), expected { $0.showRunningIndicators = false }),
      (.showDynamicApplications(true), expected { $0.showDynamicApplications = true }),
      (.dynamicApplicationLimit(8), expected { $0.dynamicApplicationLimit = 8 }),
      (.autoHideWhenDocked(false), expected { $0.autoHideWhenDocked = false }),
      (.autoHideDelay(2.5), expected { $0.autoHideDelay = 2.5 }),
      (.revealDelay(0.4), expected { $0.revealDelay = 0.4 }),
      (.hideInFullscreen(true), expected { $0.hideInFullscreen = true }),
      (.quickLaunchAllDocks(true), expected { $0.quickLaunchAllDocks = true }),
    ]
    #expect(cases.count == 18)

    for (change, expected) in cases {
      var config = DockConfig(name: "Defaults")
      config.apply(change)

      #expect(DockSettings(config) == expected, "\(change) did not reach DockSettings")
      #expect(config.settings == expected, "\(change) did not reach config.settings")
    }
  }

  @Test("Dynamic application limits clamp to the shared range")
  func dynamicApplicationLimitClamps() {
    var config = DockConfig(name: "Defaults", dynamicApplicationLimit: 99)
    #expect(
      config.dynamicApplicationLimit
        == DockConfig.dynamicApplicationLimitRange.upperBound
    )

    config.apply(.dynamicApplicationLimit(0))
    #expect(
      config.dynamicApplicationLimit
        == DockConfig.dynamicApplicationLimitRange.lowerBound
    )

    let records = (1...20).map { index in
      RecentApplicationRecord(
        bundleIdentifier: "com.example.app\(index)",
        path: "/Applications/App\(index).app",
        displayName: "App \(index)",
        lastUsedAt: Date(timeIntervalSince1970: Double(index))
      )
    }
    let capped = DynamicApplicationSectionPlanner.items(
      records: records,
      runningBundleIDs: [],
      pinnedItems: [],
      limit: 99
    )
    let floored = DynamicApplicationSectionPlanner.items(
      records: records,
      runningBundleIDs: [],
      pinnedItems: [],
      limit: 0
    )

    #expect(capped.count == DockConfig.dynamicApplicationLimitRange.upperBound)
    #expect(floored.count == DockConfig.dynamicApplicationLimitRange.lowerBound)
  }

  @Test("A settings snapshot builds a clamped dock without touching content")
  func settingsBuildConfig() throws {
    var settings = DockConfig.defaultSettings
    settings.iconSize = 999
    settings.magnification = 9
    settings.dynamicApplicationLimit = 42
    settings.cornerRadius = 0

    let config = DockConfig(settings: settings, name: "Built")

    #expect(config.name == "Built")
    #expect(config.iconSize == DockConfig.iconSizeRange.upperBound)
    #expect(config.magnification == DockConfig.magnificationRange.upperBound)
    #expect(config.dynamicApplicationLimit == 10)
    #expect(config.cornerRadius == DockConfig.cornerRadiusRange.lowerBound)
    #expect(config.settings.iconSize == DockConfig.iconSizeRange.upperBound)
  }

  @Test("Settings round-trip keeps a dock's placement edge and content")
  func settingsRoundTrip() throws {
    let placement = DockDisplayPlacement(
      displayID: UUID(),
      displayName: "Studio Display",
      edge: .left
    )
    let source = DockConfig(
      name: "Side",
      position: CGPoint(x: 12, y: 34),
      displayPlacement: placement,
      orientation: .vertical,
      items: [.separator()],
      autoHideWhenDocked: true,
      quickLaunchAllDocks: true
    )

    let rebuilt = DockConfig(
      settings: source.settings,
      id: source.id,
      name: source.name,
      position: source.position,
      displayPlacement: source.displayPlacement,
      items: source.items
    )

    #expect(rebuilt == source)
    #expect(rebuilt.displayPlacement?.edge == .left)
  }
}
