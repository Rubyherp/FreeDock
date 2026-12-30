import AppKit
import SwiftUI

// Standalone entry point for the temporary showcase build. Never start the dock delegate.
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
// All wallpaper and thumbnail artwork is drawn here.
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
// Fictional icons for the live shelf and Settings preview.
struct Tile: View {
  let index: Int
  var body: some View {
    let palette = [
      [0x26dcfb, 0x0162ee], [0xffbc56, 0xff5639], [0x6ae6c4, 0x039881], [0xc486ff, 0x6037ff],
      [0xff85af, 0xd92177], [0x364c74, 0x0c152e], [0xffdc56, 0xfa901e], [0x88b2ff, 0x473ee4],
      [0x31d9eb, 0x2168da], [0xfa99ce, 0x9e36ad], [0x55dbe8, 0x099273],
    ]
    let colors = palette[index].map(col)
    ZStack {
      RoundedRectangle(cornerRadius: 21, style: .continuous).fill(
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
      Canvas { ctx, _ in
        func line(_ coords: [(Int, Int)], width: Double = 6) {
          var p = Path()
          for (i, pt) in coords.enumerated() {
            let pos = CGPoint(x: pt.0, y: pt.1)
            if i == 0 { p.move(to: pos) } else { p.addLine(to: pos) }
          }
          ctx.stroke(
            p, with: .color(.white),
            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func circle(_ x: Double, _ y: Double, _ r: Double, _ color: Color = .white) {
          ctx.fill(
            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
            with: .color(color))
        }
        switch index {
        case 0:
          line([(16, 29), (40, 47), (64, 29)])
          line([(16, 41), (16, 57), (64, 57), (64, 41)], width: 5)
        case 1: for i in 0..<3 { line([(22, 24 + i * 16), (i == 2 ? 42 : 58, 24 + i * 16)]) }
        case 2:
          circle(33, 34, 18)
          circle(48, 47, 16, .white.opacity(0.6))
          circle(28, 33, 3, colors[1])
          circle(38, 33, 3, colors[1])
        case 3:
          line([(19, 41), (40, 19), (61, 41), (40, 62), (19, 41)])
          circle(40, 41, 5)
        case 4: line([(18, 39), (24, 39), (30, 26), (38, 55), (47, 19), (54, 43), (62, 43)])
        case 5:
          line([(18, 23), (35, 39), (18, 55)])
          line([(41, 55), (60, 55)])
        case 6:
          circle(40, 40, 22)
          circle(40, 40, 10, colors[1])
        case 7:
          line([(21, 53), (21, 37)])
          line([(40, 53), (40, 20)])
          line([(59, 53), (59, 29)])
        case 8:
          line([(16, 55), (32, 34), (43, 48), (52, 37), (65, 55), (16, 55)], width: 5)
          circle(51, 23, 6)
        case 9: for i in 0..<3 { circle(24 + Double(i) * 16, 40, 11, .white.opacity(0.7)) }
        default: line([(21, 40), (34, 53), (59, 24)], width: 8)
        }
      }
    }.frame(width: 80, height: 80)
  }
}
let actions = DockContentActions(
  onItemActivation: { _, _ in }, onItemTransfer: { _, _, _ in false }, onQuickLaunchDismiss: {},
  onAddItemsRequested: {}, onAddSmartStackRequested: { _ in }, onFolderOptionsChanged: { _, _ in },
  hasRecentFiles: { false }, onClearRecentFilesRequested: {},
  onOpenDocumentWithApplication: { _, _ in }, onOpenFilesWithApplication: { _, _ in false },
  onCanOpenFilesWithApplication: { _, _ in false }, onChooseFilesForApplication: { _ in },
  onCanMoveFilesToTrash: { _ in false }, onMoveFilesToTrash: { _ in false },
  onEmptyTrashRequested: {}, onRenameItemRequested: { _ in }, onChooseCustomIconRequested: { _ in },
  onRestoreOriginalIconRequested: { _ in }, onApplicationHoverChanged: { _, _, _ in },
  onShowApplicationWindows: { _, _ in }, onEnableWindowThumbnails: {},
  isWindowPreviewAccessibilityTrusted: { true }, isWindowPreviewScreenCaptureTrusted: { true },
  onDismissWindowPreview: {})
@MainActor func shelf(_ c: DockConfig) -> some View {
  let panel = DockPanel(dockID: c.id, contentRect: NSRect(x: 0, y: 0, width: 400, height: 80))
  return DockContentView(
    panel: panel, profileID: UUID(), items: .constant(c.items), orientation: c.orientation,
    state: DockState(config: c), itemDragCoordinator: DockItemDragCoordinator(), actions: actions
  ).fixedSize()
}
let icons = (0...10).map { photo("tile" + String($0), 90, 90, Tile(index: $0)) }
// Preview supplies an existing path for availability checks. Custom artwork overrides its icon.
let items = icons.enumerated().map { i, img in
  DockItem(
    kind: .application, path: "/System/Applications/Preview.app", label: "Studio \(i)",
    customIconData: img.tiffRepresentation)
}
var everyday = DockConfig(
  name: "Everyday", iconSize: 60,
  items: Array(items.prefix(4)) + [.separator()] + Array(items[4...6]), magnificationEnabled: false,
  itemSpacing: 5, appearance: .dark, surfaceOpacity: 0.86, cornerRadius: 23,
  showRunningIndicators: false)
let project = DockConfig(
  name: "Studio", orientation: .vertical, iconSize: 56, items: Array(items[7...]),
  magnificationEnabled: false, itemSpacing: 5, appearance: .light, surfaceOpacity: 0.9,
  cornerRadius: 22, showRunningIndicators: false)
_ = photo(
  "multiple", 920, 488,
  ZStack {
    Lake(style: 0)
    shelf(project).offset(x: -381, y: -17)
    shelf(everyday).offset(x: 52, y: 150)
  })
let model = WindowPreviewThumbnailModel()
let appID = UUID()
let windows = ["Violet Lake", "Morning Tide", "Sunset Ridge"].enumerated().map { i, title in
  DockApplicationWindow(
    id: UUID(), applicationInstanceID: appID, applicationName: "Studio", title: title,
    captureWindowID: UInt32(i + 1), isMinimized: false, isApplicationHidden: false,
    isOnScreen: true, canFocusExactly: true, isMain: i == 0, isFocused: i == 0)
}
for i in 0..<3 { model.images[windows[i].id] = photo("lake" + String(i), 332, 192, Lake(style: i)) }
let panel = WindowPreviewView(
  applicationName: "Studio", applicationIcon: icons[8], windows: windows, thumbnailModel: model,
  isThumbnailCaptureEnabled: true, keyboardSelectedWindowID: nil, onWindowSelected: { _ in },
  onEnableWindowThumbnails: {}, onHoverChanged: { _ in }, onClose: {})
_ = photo(
  "switcher", 800, 460,
  ZStack {
    Lake(style: 1)
    shelf(project).offset(x: -323, y: 0)
    panel.frame(width: 560, height: 186).offset(x: 12, y: -36)
  }, dark: true)
everyday.magnificationEnabled = true
everyday.appearance = .glass
everyday.showRunningIndicators = true
let profile = DockProfile(name: "Workday", docks: [everyday, project])
let store = DockPreferencesStore(
  profiles: [profile], activeProfileID: profile.id, onChange: { _, _ in },
  onManagementAction: { _ in })
_ = photo("settings", 940, 740, DockPreferencesView(store: store))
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
