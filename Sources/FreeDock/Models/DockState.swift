import SwiftUI

@MainActor
class DockState: ObservableObject {
  @Published var name: String
  @Published private var settings: DockSettings
  @Published var quickLaunchItems: [DockItem]?
  @Published private(set) var isQuickLaunchPresented = false
  @Published private(set) var quickLaunchFocusGeneration = 0
  private var observedItems: [DockItem]

  var iconSize: Double {
    get { settings.iconSize }
    set { settings.iconSize = newValue }
  }

  var magnificationEnabled: Bool {
    get { settings.magnificationEnabled }
    set { settings.magnificationEnabled = newValue }
  }

  var magnification: Double {
    get { settings.magnification }
    set { settings.magnification = newValue }
  }

  var itemSpacing: Double {
    get { settings.itemSpacing }
    set { settings.itemSpacing = newValue }
  }

  var appearance: DockAppearance {
    get { settings.appearance }
    set { settings.appearance = newValue }
  }

  var surfaceOpacity: Double {
    get { settings.surfaceOpacity }
    set { settings.surfaceOpacity = newValue }
  }

  var blurStyle: DockBlurStyle {
    get { settings.blurStyle }
    set { settings.blurStyle = newValue }
  }

  var cornerRadius: Double {
    get { settings.cornerRadius }
    set { settings.cornerRadius = newValue }
  }

  var shadowStrength: Double {
    get { settings.shadowStrength }
    set { settings.shadowStrength = newValue }
  }

  var showRunningIndicators: Bool {
    get { settings.showRunningIndicators }
    set { settings.showRunningIndicators = newValue }
  }

  var showDynamicApplications: Bool {
    get { settings.showDynamicApplications }
    set { settings.showDynamicApplications = newValue }
  }

  var dynamicApplicationLimit: Int {
    get { settings.dynamicApplicationLimit }
    set { settings.dynamicApplicationLimit = newValue }
  }

  init(config: DockConfig) {
    observedItems = config.items
    name = config.name
    settings = DockSettings(config)
  }

  func apply(_ config: DockConfig) {
    // Items arrive through the dock's binding. Item-only edits from
    // Preferences still need to invalidate the view once.
    if observedItems != config.items {
      objectWillChange.send()
      observedItems = config.items
    }
    if name != config.name { name = config.name }
    let updated = DockSettings(config)
    if settings != updated { settings = updated }
  }

  func presentQuickLaunch() {
    isQuickLaunchPresented = true
    quickLaunchFocusGeneration &+= 1
  }

  func dismissQuickLaunch() {
    isQuickLaunchPresented = false
  }
}
