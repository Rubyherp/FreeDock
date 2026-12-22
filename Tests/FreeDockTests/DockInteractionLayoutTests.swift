import AppKit
import Combine
import SwiftUI
import Testing

@testable import FreeDock

@Suite("Dock interaction layout")
struct DockInteractionLayoutTests {
  @Test("The append zone remains usable beside the resize grip")
  func dockAppendZoneHasRoomBesideResizeHandle() {
    #expect(DockShelfLayout.appendTargetLength - DockShelfLayout.resizeHandleThickness >= 24)
  }

  @Test("Overflow clamps only the scrolling axis while crossing its threshold")
  func dockOverflowSizingIsContinuous() {
    let items = (0..<4).map { DockItem(appPath: "/Applications/Test\($0).app") }
    for orientation in [Orientation.horizontal, .vertical] {
      let fitting = DockShelfLayout(
        items: items, dynamicItems: [], iconSize: 47,
        spacing: 3, orientation: orientation, availableLength: 284)
      let overflowing = DockShelfLayout(
        items: items, dynamicItems: [], iconSize: 52,
        spacing: 3, orientation: orientation, availableLength: 284)
      #expect(!fitting.overflows)
      #expect(overflowing.overflows)
      #expect(overflowing.viewportLength == 284)
      #expect(overflowing.viewportLength - fitting.viewportLength <= 20)
    }
  }

  @MainActor
  @Test("Changing an icon size publishes only that change")
  func dockStateDoesNotRepublishUnchangedPreferences() {
    var config = DockConfig(name: "Test")
    let state = DockState(config: config)
    var publications = 0
    let observation = state.objectWillChange.sink { publications += 1 }
    defer { observation.cancel() }
    state.apply(config)
    #expect(publications == 0)
    config.iconSize = 60
    state.apply(config)
    #expect(publications == 1)
    #expect(state.iconSize == 60)
    config.items = [DockItem(appPath: "/Applications/Added.app")]
    state.apply(config)
    #expect(publications == 2)
    state.apply(config)
    #expect(publications == 2)
  }

  @MainActor
  @Test("Hosting layout keeps the same anchor and thickness through overflow")
  func dockHostingResizeThroughOverflow() {
    _ = NSApplication.shared
    for orientation in [Orientation.horizontal, .vertical] {
      let state = DockState(config: DockConfig(name: "Fixture", iconSize: 47))
      let panel = DockPanel(
        dockID: UUID(),
        contentRect: NSRect(x: 300, y: 300, width: 250, height: 80))
      panel.dockOrientation = orientation
      panel.autoHideWhenDocked = false
      panel.setContentView(ResizeShelfFixture(state: state, orientation: orientation))
      panel.setFrameOrigin(NSPoint(x: 300, y: 300))
      let reference = panel.frame
      let token = panel.beginResizeInteraction()
      #expect(panel.isUserResizing)
      var previousCrossLength: CGFloat?
      for iconSize in [47.0, 48, 49, 50, 51, 52, 51, 50, 49, 48] {
        let hosting = panel.contentView?.subviews.first
        let previousIconSize = state.iconSize
        let previousFittingSize = hosting?.fittingSize
        state.iconSize = iconSize
        if iconSize != previousIconSize {
          pumpRunLoop { hosting?.fittingSize != previousFittingSize }
        }
        panel.resizeToFitContent()
        let crossLength = orientation == .horizontal ? panel.frame.height : panel.frame.width
        let length = orientation == .horizontal ? panel.frame.width : panel.frame.height
        if let previousCrossLength { #expect(abs(crossLength - previousCrossLength) < 3) }
        #expect(length <= 284 + 36)
        #expect(abs(panel.frame.minX - reference.minX) < 1)
        if orientation == .horizontal {
          #expect(abs(panel.frame.minY - reference.minY) < 1)
        } else {
          #expect(abs(panel.frame.maxY - reference.maxY) < 1)
        }
        previousCrossLength = crossLength
      }
      panel.endResizeInteraction(token)
      #expect(!panel.isUserResizing)
      panel.tearDown()
    }
  }

  private func pumpRunLoop(
    until condition: () -> Bool,
    timeout: TimeInterval = 1
  ) {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition(), Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.005))
    }
  }

  private struct ResizeShelfFixture: View {
    @ObservedObject var state: DockState
    let orientation: Orientation
    let items = (0..<4).map { DockItem(appPath: "/Applications/Test\($0).app") }

    var body: some View {
      let layout = DockShelfLayout(
        items: items, dynamicItems: [], iconSize: state.iconSize,
        spacing: 3, orientation: orientation, availableLength: 284)
      let headroom = max(10, state.iconSize * 0.34)
      Group {
        if orientation == .horizontal {
          HStack(spacing: 3) {
            Color.clear.frame(width: 16, height: state.iconSize + 11)
            shelf(layout, headroom: headroom)
          }
          .padding(.horizontal, 8).padding(.vertical, 7).padding(.top, headroom)
        } else {
          VStack(spacing: 3) {
            Color.clear.frame(width: state.iconSize + 11, height: 16)
            shelf(layout, headroom: headroom)
          }
          .padding(.horizontal, 7).padding(.vertical, 8).padding(.horizontal, headroom * 0.52)
        }
      }
    }

    private func shelf(_ layout: DockShelfLayout, headroom: Double) -> some View {
      DockShelfScrollView(
        orientation: orientation, viewportLength: layout.viewportLength,
        iconSize: state.iconSize, spacing: 3, headroom: headroom
      ) {
        ForEach(items) { _ in
          Color.gray.frame(width: state.iconSize + 9, height: state.iconSize + 11)
        }
        Color.clear.frame(
          width: orientation == .horizontal
            ? DockShelfLayout.appendTargetLength : state.iconSize + 6,
          height: orientation == .horizontal
            ? state.iconSize + 6 : DockShelfLayout.appendTargetLength
        )
      }
    }
  }
}
