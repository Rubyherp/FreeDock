import AppKit
import SwiftUI
import Testing

@testable import FreeDock

@MainActor
@Suite("Design preview")
struct DesignPreviewTests {
  /// Opt-in visual fixtures use synthetic profiles and never read or write the
  /// user's FreeDock configuration. Run with FREEDOCK_RENDER_DESIGN=1.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["FREEDOCK_RENDER_DESIGN"] == "1"))
  func renderPreferencesDesign() throws {
    _ = NSApplication.shared
    let paths = [
      "/System/Library/CoreServices/Finder.app",
      "/System/Applications/Notes.app",
      "/System/Applications/Calendar.app",
      "/System/Applications/Preview.app",
      "/System/Applications/Utilities/Terminal.app",
    ]
    let everyday = DockConfig(
      name: "Everyday", iconSize: 44,
      items: paths.map { DockItem(appPath: $0) }, itemSpacing: 5
    )
    let focus = DockConfig(
      name: "Focus", orientation: .vertical, items: [DockItem(appPath: paths[1])])
    let profile = DockProfile(name: "Workday", docks: [everyday, focus])
    let store = DockPreferencesStore(
      profiles: [profile, DockProfile(name: "Personal")], activeProfileID: profile.id,
      onChange: { _, _ in }, onManagementAction: { _ in }
    )
    let directory = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("output/design", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    for (name, scheme, width, height, pane) in [
      ("appearance-light", ColorScheme.light, 940.0, 740.0, PreferencesPane.appearance),
      ("appearance-dark", .dark, 940, 740, .appearance),
      ("compact-light", .light, 820, 640, .appearance),
      ("layout-light", .light, 940, 740, .layout),
      ("content-light", .light, 940, 740, .content),
      ("behavior-light", .light, 940, 740, .behavior),
      ("general-light", .light, 940, 740, .general),
      ("privacy-light", .light, 820, 640, .privacy),
      ("details-light", .light, 820, 640, .appearance),
      ("vertical-light", .light, 940, 740, .appearance),
    ] {
      store.selectedDockID = name == "vertical-light" ? focus.id : everyday.id
      let root = DockPreferencesView(
        store: store, pane: pane,
        expandedAppearanceDetails: name == "details-light"
      )
      .environment(\.colorScheme, scheme)
      .environment(\.controlActiveState, .active)
      let hosting = NSHostingView(rootView: root)
      let window = NSWindow(
        contentRect: NSRect(x: -10000, y: -10000, width: width, height: height),
        styleMask: [.borderless], backing: .buffered, defer: false
      )
      window.isReleasedWhenClosed = false
      window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
      window.contentView = hosting
      window.orderFrontRegardless()
      hosting.layoutSubtreeIfNeeded()
      RunLoop.main.run(until: Date().addingTimeInterval(0.25))
      hosting.displayIfNeeded()
      let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
      hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
      let data = try #require(bitmap.representation(using: .png, properties: [:]))
      try data.write(to: directory.appendingPathComponent(name + ".png"))
      #expect(hosting.bounds.width <= width + 1)
      #expect(hosting.bounds.height <= height + 1)
      window.orderOut(nil)
      window.close()
    }
  }
}
