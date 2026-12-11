import CoreGraphics
import Foundation
import Testing

@testable import FreeDock

/// A monitor re-plugged through a different port/hub gets a new CG display UUID
/// while keeping its name. The dock used to silently fall back to the primary
/// display and stay there; the stored label now rescues it once.
///
/// Every case here drives `resolveDisplay`, which existed before the fix, so the
/// pre-fix run fails on the expectation rather than on a missing symbol.
@Suite("Display name recovery")
struct DockDisplayNameRecoveryTests {
  private let primaryID = UUID()
  private let movedID = UUID()

  private func displays(name: String = "LG UltraFine") -> [DockDisplayDescriptor] {
    [
      DockDisplayDescriptor(
        id: primaryID,
        name: "Built-in Retina Display",
        frame: CGRect(x: 0, y: 0, width: 1_512, height: 982),
        visibleFrame: CGRect(x: 0, y: 0, width: 1_512, height: 945),
        isPrimary: true
      ),
      DockDisplayDescriptor(
        id: movedID,
        name: "LG UltraFine",
        frame: CGRect(x: 1_512, y: 0, width: 1_920, height: 1_080),
        visibleFrame: CGRect(x: 1_512, y: 0, width: 1_920, height: 1_055),
        isPrimary: false
      ),
    ]
  }

  @Test("A stale UUID is repaired by the stored display name")
  func staleUUIDResolvesByName() throws {
    let placement = DockDisplayPlacement(
      displayID: UUID(),
      displayName: "LG UltraFine",
      normalizedCenter: CGPoint(x: 0.75, y: 0.5)
    )

    let resolution = try #require(
      DockDisplayGeometry.resolveDisplay(
        for: placement, panelFrame: .zero, among: displays()))

    #expect(resolution.display.id == movedID)
    #expect(resolution.isFallback == false)
  }

  @Test("An unknown name still falls back to the stable primary")
  func unknownNameFallsBack() throws {
    let placement = DockDisplayPlacement(
      displayID: UUID(), displayName: "Disconnected Display")

    let resolution = try #require(
      DockDisplayGeometry.resolveDisplay(
        for: placement, panelFrame: .zero, among: displays()))

    #expect(resolution.display.id == primaryID)
    #expect(resolution.isFallback == true)
  }

  @Test("A missing name cannot rescue a stale UUID")
  func missingNameFallsBack() throws {
    let placement = DockDisplayPlacement(displayID: UUID())

    let resolution = try #require(
      DockDisplayGeometry.resolveDisplay(
        for: placement, panelFrame: .zero, among: displays()))

    #expect(resolution.isFallback == true)
  }

  @Test("Two identical monitors are not guessed between")
  func duplicateNamesFallBack() throws {
    let twinID = UUID()
    let twins = [
      DockDisplayDescriptor(
        id: movedID, name: "LG UltraFine",
        frame: CGRect(x: 0, y: 0, width: 1_920, height: 1_080),
        visibleFrame: CGRect(x: 0, y: 0, width: 1_920, height: 1_055),
        isPrimary: true),
      DockDisplayDescriptor(
        id: twinID, name: "LG UltraFine",
        frame: CGRect(x: 1_920, y: 0, width: 1_920, height: 1_080),
        visibleFrame: CGRect(x: 1_920, y: 0, width: 1_920, height: 1_055),
        isPrimary: false),
    ]
    let placement = DockDisplayPlacement(
      displayID: UUID(), displayName: "LG UltraFine")

    let resolution = try #require(
      DockDisplayGeometry.resolveDisplay(for: placement, panelFrame: .zero, among: twins))

    #expect(resolution.isFallback == true)
    #expect(resolution.display.id == movedID)
  }

  @Test("A live UUID wins over a matching name on another display")
  func liveUUIDWins() throws {
    let placement = DockDisplayPlacement(
      displayID: movedID,
      displayName: "Built-in Retina Display",
      normalizedCenter: CGPoint(x: 0.5, y: 0.5)
    )

    let resolution = try #require(
      DockDisplayGeometry.resolveDisplay(
        for: placement, panelFrame: .zero, among: displays()))

    #expect(resolution.display.id == movedID)
    #expect(resolution.isFallback == false)
  }
}
