import SwiftUI

@MainActor
class DockState: ObservableObject {
  @Published var name: String
  @Published var iconSize: Double
  @Published var magnificationEnabled: Bool
  @Published var magnification: Double
  @Published var itemSpacing: Double
  @Published var appearance: DockAppearance
  @Published var surfaceOpacity: Double
  @Published var blurStyle: DockBlurStyle
  @Published var cornerRadius: Double
  @Published var shadowStrength: Double
  @Published var showRunningIndicators: Bool
  @Published var showDynamicApplications: Bool
  @Published var dynamicApplicationLimit: Int
  @Published var quickLaunchItems: [DockItem]?
  @Published private(set) var isQuickLaunchPresented = false
  @Published private(set) var quickLaunchFocusGeneration = 0
  private var observedItems: [DockItem]

  init(config: DockConfig) {
    observedItems = config.items
    name = config.name
    iconSize = config.iconSize
    magnificationEnabled = config.magnificationEnabled
    magnification = config.magnification
    itemSpacing = config.itemSpacing
    appearance = config.appearance
    surfaceOpacity = config.surfaceOpacity
    blurStyle = config.blurStyle
    cornerRadius = config.cornerRadius
    shadowStrength = config.shadowStrength
    showRunningIndicators = config.showRunningIndicators
    showDynamicApplications = config.showDynamicApplications
    dynamicApplicationLimit = config.dynamicApplicationLimit
  }

  func apply(_ config: DockConfig) {
    // Items arrive through the dock's binding. Item-only edits from
    // Preferences still need to invalidate the view once.
    if observedItems != config.items {
      objectWillChange.send()
      observedItems = config.items
    }
    if name != config.name { name = config.name }
    if iconSize != config.iconSize { iconSize = config.iconSize }
    if magnificationEnabled != config.magnificationEnabled {
      magnificationEnabled = config.magnificationEnabled
    }
    if magnification != config.magnification { magnification = config.magnification }
    if itemSpacing != config.itemSpacing { itemSpacing = config.itemSpacing }
    if appearance != config.appearance { appearance = config.appearance }
    if surfaceOpacity != config.surfaceOpacity { surfaceOpacity = config.surfaceOpacity }
    if blurStyle != config.blurStyle { blurStyle = config.blurStyle }
    if cornerRadius != config.cornerRadius { cornerRadius = config.cornerRadius }
    if shadowStrength != config.shadowStrength { shadowStrength = config.shadowStrength }
    if showRunningIndicators != config.showRunningIndicators {
      showRunningIndicators = config.showRunningIndicators
    }
    if showDynamicApplications != config.showDynamicApplications {
      showDynamicApplications = config.showDynamicApplications
    }
    if dynamicApplicationLimit != config.dynamicApplicationLimit {
      dynamicApplicationLimit = config.dynamicApplicationLimit
    }
  }

  func presentQuickLaunch() {
    isQuickLaunchPresented = true
    quickLaunchFocusGeneration &+= 1
  }

  func dismissQuickLaunch() {
    isQuickLaunchPresented = false
  }
}
