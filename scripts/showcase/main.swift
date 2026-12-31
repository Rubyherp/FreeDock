import AppKit
import ScreenCaptureKit
import SwiftUI

// The social card is the only offscreen render. README images use live windows below.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let logo = NSImage(contentsOfFile: CommandLine.arguments[2])!
func col(_ v: Int) -> Color {
  Color(
    red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255,
    blue: Double(v & 255) / 255)
}
@MainActor func photo<V: View>(
  _ name: String, _ w: CGFloat, _ h: CGFloat, _ view: V, dark: Bool = false
) -> NSImage {
  let r = CGRect(x: 0, y: 0, width: w, height: h)
  let win = NSWindow(contentRect: r, styleMask: [.borderless], backing: .buffered, defer: false)
  win.isReleasedWhenClosed = false
  win.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
  win.isOpaque = false
  win.backgroundColor = .clear
  let host = NSHostingView(
    rootView: view.frame(width: w, height: h).environment(\.colorScheme, dark ? .dark : .light))
  win.contentView = host
  host.frame = r
  win.layoutIfNeeded()
  win.displayIfNeeded()
  RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
  host.layoutSubtreeIfNeeded()
  let b = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(w * 2), pixelsHigh: Int(h * 2), bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
    bitsPerPixel: 0)!
  b.size = r.size
  host.cacheDisplay(in: r, to: b)
  let data = b.representation(using: .png, properties: [:])!
  try! data.write(to: output.appendingPathComponent(name + ".png"))
  print(name, data.count)
  win.close()
  return NSImage(data: data)!
}
// Original illustration for the social card.
struct Lake: View {
  let style: Int
  var body: some View {
    Canvas { ctx, s in
      let a = [
        [0x34438b, 0x8878c7, 0xf3a6a6, 0xffdaac, 0xfeafa0, 0x7465af, 0x242f65, 0x131b47],
        [0x254881, 0x4097c1, 0x76d8d0, 0xffecb5, 0x7ac5cc, 0x4272aa, 0x164766, 0x092541],
        [0x9c4258, 0xf78363, 0xffba77, 0xffedb1, 0xf99862, 0xd55454, 0x872e56, 0x421d49],
      ][style].map(col)
      let w = s.width
      let h = s.height
      let horizon = h * 0.58
      ctx.fill(
        Path(CGRect(origin: .zero, size: s)),
        with: .linearGradient(
          Gradient(colors: Array(a[0...3])), startPoint: .zero,
          endPoint: CGPoint(x: w * 0.1, y: horizon)))
      let sx = w * (style == 0 ? 0.68 : 0.34)
      let sy = h * 0.36
      let radius = h * 0.096
      ctx.fill(
        Path(CGRect(origin: .zero, size: s)),
        with: .radialGradient(
          Gradient(colors: [col(0xffe4aa).opacity(0.56), col(0xffe4aa).opacity(0.0)]),
          center: CGPoint(x: sx, y: sy), startRadius: 0, endRadius: radius * 3.3))
      ctx.fill(
        Path(
          ellipseIn: CGRect(x: sx - radius, y: sy - radius, width: radius * 2, height: radius * 2)),
        with: .color(col(0xfff2c6)))
      ctx.fill(
        Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)),
        with: .linearGradient(
          Gradient(colors: Array(a[4...6])), startPoint: CGPoint(x: 0, y: horizon),
          endPoint: CGPoint(x: 0, y: h)))
      for i in 0..<48 {
        let j = Double(i)
        let y = horizon + h * j * 0.005
        let length = radius * (1.1 - j / 60) * (1 + 0.4 * sin(j * 7.21))
        ctx.fill(
          Path(
            roundedRect: CGRect(
              x: sx - length / 2 + sin(j * 5.1) * w * 0.014, y: y, width: length, height: 0.003 * h),
            cornerRadius: 1), with: .color(col(0xffefb7).opacity(0.58 - j / 84)))
      }
      for i in 0..<6 {
        let m = Double(i)
        let right = i % 2 == 1
        var p = Path()
        let top = 0.33 + m * 0.058
        let end = 0.59 + m * 0.056
        let span = (i < 2 ? 0.64 : (i < 4 ? 0.52 : 0.42))
        func pt(_ x: Double, _ y: Double) -> CGPoint {
          CGPoint(x: (right ? 1 - x : x) * w, y: y * h)
        }
        p.move(to: pt(-0.01, top))
        for j in 0...240 {
          let t = Double(j) / 240
          let q =
            sin(t * 13.8 + m * 3.7) * 0.056 + sin(t * 33 + m) * 0.022 + sin(t * 78 + m) * 0.005
          p.addLine(to: pt(t * span, top + (end - top) * t + q * (1 - t)))
        }
        p.addCurve(
          to: pt(-0.01, end + 0.26), control1: pt(span * 0.91, end + 0.035),
          control2: pt(0.10, end + 0.04))
        p.closeSubpath()
        ctx.fill(
          p,
          with: .linearGradient(
            Gradient(colors: [a[5 + i / 2], a[5 + i / 2].opacity(0.78)]), startPoint: pt(0, top),
            endPoint: pt(span, end)))
      }
    }
  }
}
_ = photo(
  "social", 640, 320,
  ZStack {
    Lake(style: 0)
    VStack(spacing: 8) {
      Image(nsImage: logo).resizable().frame(width: 105, height: 105)
      Text("FreeDock").font(.system(size: 54, weight: .bold)).tracking(-2)
      Text("Independent docks for macOS").font(.system(size: 20, weight: .medium))
    }.foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 10, y: 3)
  })

@available(macOS 14.4, *)
@MainActor
func capture(_ root: URL) async throws {
  let home = FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath()
  // AppDelegate creates its ConfigManager immediately. Never let it open a real profile.
  guard home.path == root.appendingPathComponent("home").resolvingSymlinksInPath().path,
    let wallpaper = NSImage(contentsOf: root.appendingPathComponent("wallpaper.jpg"))
  else { throw CocoaError(.fileReadInvalidFileName) }
  let screen = NSScreen.screens[0]
  let stage = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 1040, height: 490),
    styleMask: .borderless, backing: .buffered, defer: false)
  stage.hasShadow = false
  stage.isReleasedWhenClosed = false
  stage.contentView = NSHostingView(
    rootView: GeometryReader { bounds in
      Image(nsImage: wallpaper).resizable().scaledToFill()
        .frame(width: bounds.size.width, height: bounds.size.height)
        .offset(y: bounds.size.width > 1000 ? 40 : 0)
        .clipped()
    })
  stage.ignoresMouseEvents = true
  stage.center()
  stage.orderFrontRegardless()

  func shot(_ name: String, _ windows: [NSWindow], _ frame: CGRect) async throws {
    try await Task.sleep(for: .milliseconds(750))
    // Capture only the windows named by this scene. Never fall back to the whole display.
    let content = try await SCShareableContent.currentProcess
    let ids = Set(windows.map { CGWindowID($0.windowNumber) })
    let selected = content.windows.filter { ids.contains($0.windowID) }
    guard selected.count == ids.count,
      let display = content.displays.first(where: {
        $0.displayID == CGMainDisplayID()
      })
    else { throw CocoaError(.fileReadUnknown) }
    let filter = SCContentFilter(display: display, including: selected)
    let config = SCStreamConfiguration()
    config.sourceRect = CGRect(
      x: frame.minX, y: screen.frame.maxY - frame.maxY, width: frame.width, height: frame.height)
    config.width = Int(frame.width * 2)
    config.height = Int(frame.height * 2)
    config.showsCursor = false
    config.colorSpaceName = CGColorSpace.sRGB
    let image = try await SCScreenshotManager.captureImage(
      contentFilter: filter, configuration: config)
    guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    print("Captured \(name) at \(image.width) × \(image.height)")
    try png.write(to: root.appendingPathComponent(name + ".png"))
  }

  func pin(_ name: String) throws -> DockItem {
    let base =
      name == "Finder"
      ? "/System/Library/CoreServices"
      : (name == "Safari" ? "/Applications" : "/System/Applications")
    let url = URL(fileURLWithPath: base).appendingPathComponent(name + ".app")
    guard let item = DockItem.pinnedItem(at: url.resolvingSymlinksInPath()) else {
      throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
    }
    return item
  }
  let project = home.appendingPathComponent("Field Notes")
  for name in [
    "Audio", "Contact Sheets", "Drafts", "Edits", "Exports", "Locations", "Maps", "Negatives",
    "Photos", "Prints", "References", "Research", "Selects", "Sources", "Video",
  ] {
    try FileManager.default.createDirectory(
      at: project.appendingPathComponent(name), withIntermediateDirectories: true)
  }
  let folder = DockItem(
    kind: .folder, path: project.path, folderOptions: FolderStackOptions(presentation: .grid))
  let work = DockConfig(
    name: "Everyday", iconSize: 74,
    items: try ["Finder", "Safari", "Messages", "Mail", "Maps", "Notes", "Reminders"].map(pin)
      + [.separator(), folder],
    autoHideWhenDocked: false, magnificationEnabled: false, itemSpacing: 5,
    appearance: .dark, surfaceOpacity: 0.84, cornerRadius: 27, showRunningIndicators: false)
  let studio = DockConfig(
    name: "Studio", orientation: .vertical, iconSize: 68,
    items: try ["Photos", "Freeform", "Preview", "Music"].map(pin),
    autoHideWhenDocked: false, magnificationEnabled: false, itemSpacing: 4,
    appearance: .light, surfaceOpacity: 0.86, cornerRadius: 25, showRunningIndicators: false)
  let delegate = AppDelegate()
  delegate.configManager.config = AppConfig(profiles: [
    DockProfile(name: "Workday", docks: [work, studio])
  ])
  delegate.restoreDocks()
  guard let horizontal = delegate.dockPanels[work.id], let vertical = delegate.dockPanels[studio.id]
  else { throw CocoaError(.fileReadUnknown) }
  let scene = stage.frame
  horizontal.setFrameOrigin(
    CGPoint(x: scene.maxX - horizontal.frame.width - 43, y: scene.minY + 50))
  vertical.setFrameOrigin(CGPoint(x: scene.minX + 46, y: scene.midY - vertical.frame.height / 2))
  try await shot("multiple", [stage, horizontal, vertical], scene)

  // Search through the dock’s own field without sending system-wide keystrokes.
  delegate.tearDownDock(studio.id)
  delegate.dockStates[work.id]?.appearance = .light
  delegate.toggleQuickLaunch()
  try await Task.sleep(for: .milliseconds(400))
  horizontal.setFrameOrigin(
    CGPoint(x: scene.midX - horizontal.frame.width / 2, y: scene.midY - horizontal.frame.height / 2)
  )
  guard let input = horizontal.firstResponder as? NSTextView else {
    throw CocoaError(.fileReadUnknown)
  }
  input.insertText("ma", replacementRange: NSRange(location: 0, length: input.string.utf16.count))
  try await shot("quick", [stage, horizontal], horizontal.frame.insetBy(dx: -42, dy: -35))
  guard input.string == "ma" else {
    print("Quick Launch input changed during capture. Leave the keyboard idle and try again.")
    throw CocoaError(.userCancelled)
  }
  delegate.endQuickLaunch(reactivatePreviousApplication: false)
  delegate.closeAllDockPanels()

  // Open the sample folder through the same action as an item click.
  let files = DockConfig(
    name: "Projects", orientation: .vertical, iconSize: 64,
    items: try [pin("Finder"), pin("Preview"), folder, pin("Notes"), pin("Photos")],
    autoHideWhenDocked: false, magnificationEnabled: false, itemSpacing: 3,
    appearance: .dark, surfaceOpacity: 0.93, cornerRadius: 22, showRunningIndicators: false)
  let saved = delegate.configManager.config
  delegate.configManager.config = AppConfig(docks: [files])
  delegate.restoreDocks()
  guard let shelf = delegate.dockPanels[files.id] else { throw CocoaError(.fileReadUnknown) }
  stage.setFrame(NSRect(x: 52, y: 100, width: 724, height: 560), display: true)
  shelf.setFrameOrigin(
    CGPoint(x: stage.frame.minX + 38, y: stage.frame.midY - shelf.frame.height / 2))
  let source = CGRect(
    x: shelf.frame.minX, y: shelf.frame.midY - 32, width: shelf.frame.width, height: 64)
  delegate.activateDockItem(folder, sourceRect: source, in: shelf)
  guard let stack = shelf.childWindows?.first else { throw CocoaError(.fileReadUnknown) }
  try await shot("folder", [stage, shelf, stack], stage.frame)
  delegate.closeAllDockPanels()

  delegate.configManager.config = saved
  stage.orderOut(nil)
  delegate.showPreferences()
  guard let preferences = delegate.preferencesWindowController?.window else {
    throw CocoaError(.fileReadUnknown)
  }
  preferences.center()
  try await shot("settings", [preferences], preferences.frame)
}

if #available(macOS 14.4, *) {
  Task { @MainActor in
    do {
      try await capture(output)
      exit(0)
    } catch {
      print(error)
      exit(1)
    }
  }
  app.run()
} else {
  print("Live captures require macOS 14.4 or newer.")
  exit(1)
}
