import Foundation
import Testing

@testable import FreeDock

@Suite("Profile automation")
struct ProfileAutomationTests {
  @Test("Application and display rules match their owning profile")
  func matching() {
    let work = DockProfile(
      name: "Work",
      automationRules: [
        ProfileAutomationRule(
          triggerKind: .application,
          value: "com.apple.dt.Xcode",
          label: "Xcode"
        )
      ]
    )
    let presentation = DockProfile(
      name: "Presentation",
      automationRules: [
        ProfileAutomationRule(
          triggerKind: .display,
          value: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE",
          label: "Studio Display"
        )
      ]
    )

    #expect(
      ProfileAutomationPlanner.matchingProfileID(
        triggerKind: .application,
        value: "com.apple.dt.xcode",
        profiles: [work, presentation]
      ) == work.id)
    #expect(
      ProfileAutomationPlanner.matchingProfileID(
        triggerKind: .display,
        value: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE",
        profiles: [work, presentation]
      ) == presentation.id)
  }

  @Test("Disabled rules do not activate profiles")
  func disabled() {
    let profile = DockProfile(
      name: "Work",
      automationRules: [
        ProfileAutomationRule(
          triggerKind: .application,
          value: "com.example.Editor",
          label: "Editor",
          isEnabled: false
        )
      ]
    )
    #expect(
      ProfileAutomationPlanner.matchingProfileID(
        triggerKind: .application,
        value: "com.example.Editor",
        profiles: [profile]
      ) == nil)
  }

  @Test("A matching display rule remembers the profile it displaced")
  func displayRuleSetTransition() {
    let work = DockProfile(name: "Work")
    let presentation = DockProfile(
      name: "Presentation",
      automationRules: [
        ProfileAutomationRule(
          triggerKind: .display,
          value: "DISPLAY-A",
          label: "Studio Display"
        )
      ]
    )
    var state = DisplayAutomationState()

    let decision = ProfileAutomationPlanner.displayAutomationTransition(
      connectedDisplayIDs: ["DISPLAY-A"],
      profiles: [work, presentation],
      activeProfileID: work.id,
      state: &state
    )

    #expect(decision == DisplayAutomationDecision(profileID: presentation.id, isRuleMatch: true))
    #expect(
      state.fallback
        == DisplayAutomationFallback(
          profileID: work.id,
          triggeredProfileID: presentation.id
        )
    )
  }

  @Test("A second display match keeps the original fallback profile")
  func displayRuleKeepsOriginalFallback() {
    let work = DockProfile(name: "Work")
    let studio = DockProfile(
      name: "Studio",
      automationRules: [
        ProfileAutomationRule(triggerKind: .display, value: "DISPLAY-A", label: "A")
      ]
    )
    let meeting = DockProfile(
      name: "Meeting",
      automationRules: [
        ProfileAutomationRule(triggerKind: .display, value: "DISPLAY-B", label: "B")
      ]
    )
    var state = DisplayAutomationState(
      fallback: DisplayAutomationFallback(
        profileID: work.id, triggeredProfileID: studio.id)
    )

    let decision = ProfileAutomationPlanner.displayAutomationTransition(
      connectedDisplayIDs: ["DISPLAY-B"],
      profiles: [work, studio, meeting],
      activeProfileID: studio.id,
      state: &state
    )

    #expect(decision == DisplayAutomationDecision(profileID: meeting.id, isRuleMatch: true))
    #expect(
      state.fallback
        == DisplayAutomationFallback(
          profileID: work.id,
          triggeredProfileID: meeting.id
        )
    )
  }

  @Test("Disconnecting the rule display restores the displaced profile")
  func displayDisconnectRestoresFallback() {
    let work = DockProfile(name: "Work")
    let presentation = DockProfile(name: "Presentation")
    var state = DisplayAutomationState(
      fallback: DisplayAutomationFallback(
        profileID: work.id, triggeredProfileID: presentation.id)
    )

    let decision = ProfileAutomationPlanner.displayAutomationTransition(
      connectedDisplayIDs: [],
      profiles: [work, presentation],
      activeProfileID: presentation.id,
      state: &state
    )

    #expect(decision == DisplayAutomationDecision(profileID: work.id, isRuleMatch: false))
    #expect(state.fallback == nil)
  }

  @Test("A fallback is dropped when the active profile moved on")
  func displayFallbackDroppedWhenActiveChanged() {
    let work = DockProfile(name: "Work")
    let presentation = DockProfile(name: "Presentation")
    let other = DockProfile(name: "Other")
    var state = DisplayAutomationState(
      fallback: DisplayAutomationFallback(
        profileID: work.id, triggeredProfileID: presentation.id)
    )

    let decision = ProfileAutomationPlanner.displayAutomationTransition(
      connectedDisplayIDs: [],
      profiles: [work, presentation, other],
      activeProfileID: other.id,
      state: &state
    )

    #expect(decision == nil)
    #expect(state.fallback == nil)
  }

  @Test("No display rule and no fallback leaves the state untouched")
  func displayNoOpTransition() {
    let work = DockProfile(name: "Work")
    var state = DisplayAutomationState()

    let decision = ProfileAutomationPlanner.displayAutomationTransition(
      connectedDisplayIDs: ["DISPLAY-Z"],
      profiles: [work],
      activeProfileID: work.id,
      state: &state
    )

    #expect(decision == nil)
    #expect(state == DisplayAutomationState())
  }

  @Test("Older profiles decode with no automation rules")
  func migration() throws {
    let id = UUID()
    let data = Data(
      """
      { "id": "\(id.uuidString)", "name": "Legacy", "docks": [] }
      """.utf8)
    let profile = try JSONDecoder().decode(DockProfile.self, from: data)
    #expect(profile.automationRules.isEmpty)
  }
}
