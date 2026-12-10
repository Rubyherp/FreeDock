import Cocoa
import Testing

@testable import FreeDock

/// A drag session must not outlive the gesture. Before the fix a session ended
/// only on mouse-up or a 120 s expiry, so Escape-cancelled drags kept
/// `activeSession` alive and the dock suspended.
@MainActor
@Suite("Dock drag session end")
struct DockDragSessionEndTests {
  private func beginSession(_ coordinator: DockItemDragCoordinator) throws
    -> DockItemDragSession
  {
    _ = coordinator.beginDrag(profileID: UUID(), sourceDockID: UUID(), itemID: UUID())
    return try #require(coordinator.activeSession)
  }

  /// Drives the coordinator's key handler directly: a real `NSApp.sendEvent`
  /// would also reach the monitors of coordinators owned by tests running in
  /// parallel, and end their sessions.
  private func keyEvent(keyCode: UInt16, characters: String) -> NSEvent {
    NSEvent.keyEvent(
      with: .keyDown,
      location: .zero,
      modifierFlags: [],
      timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: 0,
      context: nil,
      characters: characters,
      charactersIgnoringModifiers: characters,
      isARepeat: false,
      keyCode: keyCode
    )!
  }

  @Test("Escape ends the drag session and is swallowed")
  func escapeEndsSession() throws {
    let coordinator = DockItemDragCoordinator()
    var endedSessions: [UUID] = []
    coordinator.onSessionEnded = { endedSessions.append($0.id) }

    let session = try beginSession(coordinator)
    let consumed = coordinator.handleKeyDown(keyEvent(keyCode: 53, characters: "\u{1b}"))

    #expect(consumed == nil)
    #expect(coordinator.activeSession == nil)
    #expect(endedSessions == [session.id])
  }

  @Test("Other keys leave the session running and pass through")
  func otherKeysDoNotEndSession() throws {
    let coordinator = DockItemDragCoordinator()
    let session = try beginSession(coordinator)

    let passed = coordinator.handleKeyDown(keyEvent(keyCode: 0, characters: "a"))

    #expect(passed != nil)
    #expect(coordinator.activeSession?.id == session.id)
    coordinator.cancel()
  }

  @Test("Escape without a session is ignored")
  func escapeWithoutSessionPassesThrough() {
    let coordinator = DockItemDragCoordinator()

    let passed = coordinator.handleKeyDown(keyEvent(keyCode: 53, characters: "\u{1b}"))

    #expect(passed != nil)
    #expect(coordinator.activeSession == nil)
  }

  @Test("A new drag works after an Escape-ended session")
  func dragAfterEscapeStartsCleanly() throws {
    let coordinator = DockItemDragCoordinator()

    _ = try beginSession(coordinator)
    _ = coordinator.handleKeyDown(keyEvent(keyCode: 53, characters: "\u{1b}"))
    #expect(coordinator.activeSession == nil)

    let second = try beginSession(coordinator)
    #expect(coordinator.activeSession?.id == second.id)

    coordinator.cancel()
    #expect(coordinator.activeSession == nil)
  }
}
